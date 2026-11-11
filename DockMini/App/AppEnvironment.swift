import AppKit
import SwiftUI

@MainActor
final class AppEnvironment: ObservableObject {
    @Published var configuration = DockConfiguration()
    @Published private(set) var pinnedWindows: [PinnedWindow] = []
    @Published private(set) var dragMonitorStatus: DragMonitorStatus = .stopped
    @Published private(set) var isInputMonitoringAuthorized = false
    @Published private(set) var isAccessibilityAuthorized = false
    @Published private(set) var isScreenRecordingAuthorized = false
    @Published private(set) var activationErrorMessage: String?
    @Published private(set) var activationRequiresAccessibility = false
    @Published private(set) var isPinnedPersistenceEnabled = false
    @Published private(set) var pendingReattachmentCount = 0
    @Published private(set) var isPinShortcutConflicting = false
    @Published private(set) var permissionPromptHint: PrivacySettingsPane?
    @Published private(set) var launchAtLoginState: LaunchAtLoginState = .disabled
    @Published private(set) var launchAtLoginFailed = false

    let dockController: DockController
    let permissionManager: PermissionManaging
    let launchAtLogin: LaunchAtLoginManaging
    private let toast = ToastPresenter()
    private var settingsWindowController: SettingsWindowController?
    private let windowDiscovery: WindowDiscoveryService
    private let windowActivation: WindowActivationService
    private let dragMonitor: WindowDragMonitor
    private let windowCapture: WindowCaptureService
    private let windowObservation: WindowObservationService
    private let dockStore: DockStore
    private let globalHotKey = GlobalHotKeyService()
    private let processIdentifier = Int32(ProcessInfo.processInfo.processIdentifier)
    private var pinningWasRequested = false
    private var previousApplicationToken: NSObjectProtocol?
    private var previousFrontmostProcessIdentifier: Int32?
    private var permissionStatusRefreshTask: Task<Void, Never>?
    private var permissionPromptHintTask: Task<Void, Never>?
    private var pinnedWindowMonitorTask: Task<Void, Never>?
    private var pinnedWindowMissCounts: [UUID: Int] = [:]

    init() {
        if let data = UserDefaults.standard.data(forKey: "dockMini.configuration"),
           let savedConfiguration = try? JSONDecoder().decode(DockConfiguration.self, from: data) {
            configuration = savedConfiguration.validated()
        }
        let permissionManager = PermissionManager()
        self.permissionManager = permissionManager
        self.launchAtLogin = LaunchAtLoginService()
        self.dockController = DockController()
        self.windowDiscovery = WindowDiscoveryService()
        self.windowActivation = WindowActivationService(windowDiscovery: windowDiscovery)
        self.dragMonitor = WindowDragMonitor()
        self.windowCapture = WindowCaptureService()
        self.windowObservation = WindowObservationService()
        self.dockStore = DockStore()
        previousFrontmostProcessIdentifier = NSWorkspace.shared.frontmostApplication.map { Int32($0.processIdentifier) }
        previousApplicationToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  application.processIdentifier != ProcessInfo.processInfo.processIdentifier
            else { return }
            Task { @MainActor [weak self] in
                self?.previousFrontmostProcessIdentifier = Int32(application.processIdentifier)
            }
        }
        self.isPinnedPersistenceEnabled = dockStore.isPersistenceEnabled
        self.launchAtLoginState = launchAtLogin.state
        if dockStore.isPersistenceEnabled {
            pinnedWindows = dockStore.items.map(PinnedWindow.init(restored:))
            pendingReattachmentCount = pinnedWindows.count
        }
        dockController.onActivateWindow = { [weak self] window in
            self?.activate(window)
        }
        dockController.onOpenAccessibilitySettings = { [weak self] in
            self?.openAccessibilitySettings()
        }
        permissionManager.onSettingsOpenFailed = { [weak self] pane in
            self?.presentSettingsOpenFailure(pane)
        }
        dockController.onPreviewWindow = { [weak self] window, onFrame in
            self?.startPreview(for: window, onFrame: onFrame)
        }
        dockController.onCapturePinnedSnapshot = { [weak self] window, onFrame in
            self?.capturePinnedSnapshot(for: window, onFrame: onFrame)
        }
        dockController.onStopPreview = { [weak self] in
            guard let self else { return }
            Task { await self.windowCapture.stopPreview() }
        }
        dockController.onOpenScreenRecordingSettings = { [weak self] in
            self?.openScreenRecordingSettings()
        }
        dockController.onRetryWindow = { [weak self] window in
            self?.retryPinnedWindow(id: window.id)
        }
        dockController.onRemoveWindow = { [weak self] window in
            self?.removePinnedWindow(id: window.id)
        }
        dockController.onReorderWindows = { [weak self] from, to in
            self?.reorderPinnedWindows(from: from, to: to)
        }
        dockController.onConfigurationChange = { [weak self] configuration in
            guard let self else { return }
            self.configuration = configuration
            self.globalHotKey.update(shortcut: configuration.pinShortcut)
            if let data = try? JSONEncoder().encode(configuration) {
                UserDefaults.standard.set(data, forKey: "dockMini.configuration")
            }
        }
        globalHotKey.onRegistrationChange = { [weak self] isConflicting in
            self?.isPinShortcutConflicting = isConflicting
        }
        dockController.onChooseReattachment = { [weak self] window in
            self?.beginReattachment(id: window.id)
        }
        dockController.apply(configuration)
        dockController.updatePinnedWindows(pinnedWindows)
        globalHotKey.onPress = { [weak self] in self?.addFrontmostWindow(announcesSuccess: true) }
        globalHotKey.update(shortcut: configuration.pinShortcut)
    }

    func updateConfiguration(_ newValue: DockConfiguration) {
        let validated = newValue.validated()
        configuration = validated
        globalHotKey.update(shortcut: validated.pinShortcut)
        if let data = try? JSONEncoder().encode(validated) {
            UserDefaults.standard.set(data, forKey: "dockMini.configuration")
        }
        dockController.apply(validated)
        settingsWindowController?.refreshLocalizedTitle()
    }

    func setPinShortcutRecording(_ isRecording: Bool) {
        globalHotKey.update(shortcut: isRecording ? .disabled : configuration.pinShortcut)
    }

    func showDockPanel() {
        dockController.show()
    }

    func startDockPanel() {
        dockController.start()
        guard !pinningWasRequested else { return }
        pinningWasRequested = true
        refreshPermissionStatuses()
        startWindowPinning()
        autoReattachUnambiguousSavedWindows()
        startPinnedWindowMonitoring()
    }

    func startWindowPinning() {
        pinningWasRequested = true
        guard permissionManager.inputMonitoringAuthorized() else {
            dragMonitor.stop()
            windowObservation.stop()
            dragMonitorStatus = .inputMonitoringRequired
            dockController.setPinningStatus(dragMonitorStatus)
            return
        }
        guard permissionManager.accessibilityAuthorized() else {
            dragMonitor.stop()
            windowObservation.stop()
            dragMonitorStatus = .accessibilityDenied
            dockController.setPinningStatus(dragMonitorStatus)
            return
        }
        if dragMonitorStatus == .listening { return }
        let started = dragMonitor.start(
            candidateAtPoint: { [weak self] point in
                guard let self else { return nil }
                return self.windowDiscovery.candidate(at: point, excludingProcessID: self.processIdentifier)
            },
            isCurrent: { [weak self] candidate in
                self?.windowDiscovery.isCurrent(candidate) ?? false
            },
            isDropTarget: { [weak self] point in
                self?.dockController.windowDiscoveryBounds.contains(point) ?? false
            },
            shouldIgnoreDragOrigin: { [weak self] point in
                self?.dockController.windowDiscoveryBounds.contains(point) ?? false
            },
            onDragLocation: { [weak self] point, candidate in
                self?.handleDragLocation(point, candidate: candidate)
            },
            onDragEnded: { [weak self] in
                self?.dockController.clearDropInsertion()
            },
            onDrop: { [weak self] candidate, point in
                guard let self else { return .stale }
                let insertionIndex = self.dockController.pinnedWindowInsertionIndex(atCoreGraphicsPoint: point)
                return self.pin(candidate, insertionIndex: insertionIndex)
            },
            onStatusChange: { [weak self] status in
                self?.dragMonitorStatus = status
                self?.dockController.setPinningStatus(status)
            }
        )
        if !started, dragMonitorStatus == .stopped {
            dragMonitorStatus = .eventTapUnavailable
        }
        if started {
            windowObservation.start { [weak self] event in
                self?.handleWindowLifecycle(event)
            }
        }
        autoReattachUnambiguousSavedWindows()
    }

    func refreshWindowPinningPermission() {
        guard pinningWasRequested else { return }
        startWindowPinning()
    }

    func refreshPermissionStatuses() {
        let wasInputMonitoringAuthorized = isInputMonitoringAuthorized
        let wasAccessibilityAuthorized = isAccessibilityAuthorized
        isInputMonitoringAuthorized = permissionManager.inputMonitoringAuthorized()
        isAccessibilityAuthorized = permissionManager.accessibilityAuthorized()
        isScreenRecordingAuthorized = permissionManager.screenRecordingAuthorized()
        if wasInputMonitoringAuthorized != isInputMonitoringAuthorized ||
            wasAccessibilityAuthorized != isAccessibilityAuthorized {
            refreshWindowPinningPermission()
        }
        if let permissionPromptHint, isAuthorized(permissionPromptHint) {
            self.permissionPromptHint = nil
        }
    }

    private func isAuthorized(_ pane: PrivacySettingsPane) -> Bool {
        switch pane {
        case .accessibility: permissionManager.accessibilityAuthorized()
        case .inputMonitoring: permissionManager.inputMonitoringAuthorized()
        case .screenRecording: permissionManager.screenRecordingAuthorized()
        }
    }

    private func schedulePermissionPromptHint(for pane: PrivacySettingsPane) {
        permissionPromptHint = nil
        permissionPromptHintTask?.cancel()
        permissionPromptHintTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(2))
            } catch {
                return
            }
            // A system prompt normally takes focus from Dock Mini, so an active app with no grant suggests none appeared.
            guard let self, !self.isAuthorized(pane), NSApp.isActive else { return }
            self.permissionPromptHint = pane
        }
    }

    private func presentSettingsOpenFailure(_ pane: PrivacySettingsPane) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = localized(.dockMini)
        alert.informativeText = String(format: localized(.settingsOpenFailed), localized(pane.labelKey))
        alert.runModal()
    }

    func requestInputMonitoringPermission() {
        _ = permissionManager.requestInputMonitoringAccess()
        schedulePermissionPromptHint(for: .inputMonitoring)
        refreshPermissionStatuses()
        refreshWindowPinningPermission()
        schedulePermissionStatusRefresh()
    }

    func requestAccessibilityPermission() {
        _ = permissionManager.requestAccessibilityAccess()
        schedulePermissionPromptHint(for: .accessibility)
        refreshPermissionStatuses()
        refreshWindowPinningPermission()
        schedulePermissionStatusRefresh()
    }

    func requestScreenRecordingPermission() {
        _ = permissionManager.requestScreenRecordingAccess()
        schedulePermissionPromptHint(for: .screenRecording)
        refreshPermissionStatuses()
        schedulePermissionStatusRefresh()
    }

    func refreshPermissionStatusAndRetry() {
        launchAtLoginState = launchAtLogin.state
        refreshPermissionStatuses()
        refreshWindowPinningPermission()
        schedulePermissionStatusRefresh()
    }

    func openInputMonitoringSettings() {
        settingsWindowController?.prepareForExternalApplication()
        permissionManager.openInputMonitoringSettings()
        schedulePermissionStatusRefresh()
    }

    func openAccessibilitySettings() {
        settingsWindowController?.prepareForExternalApplication()
        permissionManager.openAccessibilitySettings()
        schedulePermissionStatusRefresh()
    }

    func openScreenRecordingSettings() {
        settingsWindowController?.prepareForExternalApplication()
        permissionManager.openScreenRecordingSettings()
        schedulePermissionStatusRefresh()
    }

    func setLaunchAtLoginEnabled(_ enabled: Bool) {
        do {
            try launchAtLogin.setEnabled(enabled)
            launchAtLoginFailed = false
        } catch {
            launchAtLoginFailed = true
        }
        launchAtLoginState = launchAtLogin.state
    }

    func openLoginItemsSettings() {
        launchAtLogin.openLoginItemsSettings()
    }

    func restartDockMini() {
        AppRelauncher.relaunch()
    }

    func applicationDidBecomeActive() {
        launchAtLoginState = launchAtLogin.state
        refreshPermissionStatuses()
        schedulePermissionStatusRefresh()
        settingsWindowController?.restoreAfterExternalApplication()
        guard pinningWasRequested else { return }
        startWindowPinning()
    }

    private func schedulePermissionStatusRefresh() {
        permissionStatusRefreshTask?.cancel()
        permissionStatusRefreshTask = Task { @MainActor [weak self] in
            for _ in 0..<240 {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
                guard let self else { return }
                self.refreshPermissionStatuses()
                if self.isInputMonitoringAuthorized && self.isAccessibilityAuthorized && self.isScreenRecordingAuthorized {
                    return
                }
            }
        }
    }

    /// Periodically removes pinned items whose app has quit or whose window no longer exists.
    private func startPinnedWindowMonitoring() {
        guard pinnedWindowMonitorTask == nil else { return }
        pinnedWindowMonitorTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return
                }
                guard let self else { return }
                self.reconcilePinnedWindows()
            }
        }
    }

    private func reconcilePinnedWindows() {
        var removals: [UUID] = []
        for window in pinnedWindows {
            // Restored items have no window yet; they are waiting for the user or an automatic binding.
            guard window.availability != .needsReattachment, let processIdentifier = window.processIdentifier else {
                pinnedWindowMissCounts[window.id] = nil
                continue
            }
            let processRunning = windowDiscovery.isProcessRunning(processIdentifier)
            let windowPresent = processRunning && isPinnedWindowPresent(window)
            switch PinnedWindowPresence.decision(
                processRunning: processRunning,
                windowPresent: windowPresent,
                consecutiveMisses: pinnedWindowMissCounts[window.id] ?? 0
            ) {
            case let .keep(consecutiveMisses):
                pinnedWindowMissCounts[window.id] = consecutiveMisses
            case .remove:
                removals.append(window.id)
            }
        }
        let currentIDs = Set(pinnedWindows.map(\.id))
        pinnedWindowMissCounts = pinnedWindowMissCounts.filter { currentIDs.contains($0.key) }
        for id in removals {
            pinnedWindowMissCounts[id] = nil
            removePinnedWindow(id: id)
        }
    }

    private func isPinnedWindowPresent(_ window: PinnedWindow) -> Bool {
        guard let runtimeWindowID = window.runtimeWindowID, let processIdentifier = window.processIdentifier else { return false }
        return windowDiscovery.isCurrent(WindowCandidate(
            windowID: runtimeWindowID,
            processIdentifier: processIdentifier,
            bundleIdentifier: window.bundleIdentifier,
            title: window.title,
            ownerName: nil,
            bounds: window.bounds ?? .zero
        ))
    }

    func removePinnedWindow(id: UUID) {
        pinnedWindows.removeAll { $0.id == id }
        dockStore.remove(id: id)
        updatePersistenceState()
        dockController.updatePinnedWindows(pinnedWindows)
        if pinnedWindows.isEmpty {
            activationErrorMessage = nil
            activationRequiresAccessibility = false
            dockController.setActivationError(message: nil, requiresAccessibility: false)
        }
    }

    func reorderPinnedWindows(from source: Int, to destination: Int) {
        guard pinnedWindows.indices.contains(source),
              pinnedWindows.indices.contains(destination),
              source != destination
        else { return }
        pinnedWindows = PinnedWindowOrder.movingItem(in: pinnedWindows, from: source, to: destination)
        syncPinnedPersistence()
        dockController.updatePinnedWindows(pinnedWindows)
    }

    func addFrontmostWindow(announcesSuccess: Bool = false) {
        Task { @MainActor in
            guard permissionManager.accessibilityAuthorized() else {
                activationErrorMessage = localized(.activeWindowAccessibilityRequired)
                activationRequiresAccessibility = true
                dockController.setActivationError(message: activationErrorMessage, requiresAccessibility: true)
                return
            }
            guard let targetProcessIdentifier = previousFrontmostProcessIdentifier,
                  let candidate = windowDiscovery.frontmostWindowCandidate(
                    processIdentifier: targetProcessIdentifier,
                    excludingProcessID: processIdentifier
                  ) else {
                toast.show(localized(.noActiveAppWindow))
                return
            }
            let result = pin(candidate)
            if result == .alreadyPinned {
                toast.show(localized(.alreadyPinned))
            } else if result == .stale {
                toast.show(localized(.activeWindowChanged))
            } else if result == .pinned, announcesSuccess {
                let appName = candidate.ownerName ?? candidate.bundleIdentifier
                let title = candidate.title.flatMap { $0.isEmpty ? nil : $0 } ?? localized(.untitled)
                toast.show(String(format: localized(.windowPinnedToast), appName, title))
            }
        }
    }

    func setPinnedPersistenceEnabled(_ enabled: Bool) {
        guard enabled != isPinnedPersistenceEnabled else { return }
        if enabled {
            dockStore.enable(with: pinnedWindows)
            if pinnedWindows.isEmpty {
                pinnedWindows = dockStore.items.map(PinnedWindow.init(restored:))
            }
        } else {
            dockStore.disableAndClear()
        }
        updatePersistenceState()
        dockController.updatePinnedWindows(pinnedWindows)
    }

    func clearSavedWindows() {
        let alert = NSAlert()
        alert.messageText = localized(.clearSavedWindowsTitle)
        alert.informativeText = localized(.clearSavedWindowsMessage)
        alert.addButton(withTitle: localized(.clearAll))
        alert.addButton(withTitle: localized(.cancel))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        dockStore.clearAll()
        pinnedWindows = []
        dockController.updatePinnedWindows(pinnedWindows)
        updatePersistenceState()
    }

    /// Binds restored entries automatically only when their app has exactly one eligible window.
    /// Multiple candidates stay unresolved so the user chooses; titles are never used for matching.
    func autoReattachUnambiguousSavedWindows() {
        guard pinnedWindows.contains(where: { $0.availability == .needsReattachment }) else { return }
        Task { @MainActor in
            guard let candidates = try? await windowDiscovery.allSessionWindowCandidates() else { return }
            var didReattach = false
            for savedWindow in pinnedWindows where savedWindow.availability == .needsReattachment {
                let savedItem = PersistedPinnedWindow(window: savedWindow)
                let eligible = windowDiscovery.reattachableWindowCandidates(bundleIdentifier: savedWindow.bundleIdentifier)
                guard eligible.count == 1,
                      let candidate = eligible.first,
                      WindowReattachmentResolver.canReattach(candidate, to: savedItem, among: candidates),
                      windowDiscovery.isCurrent(candidate),
                      !pinnedWindows.contains(where: {
                          $0.id != savedWindow.id &&
                              $0.runtimeWindowID == candidate.windowID &&
                              $0.processIdentifier == candidate.processIdentifier &&
                              $0.bundleIdentifier == candidate.bundleIdentifier
                      }),
                      let index = pinnedWindows.firstIndex(where: { $0.id == savedWindow.id })
                else { continue }
                pinnedWindows[index].reattach(to: candidate)
                didReattach = true
            }
            guard didReattach else { return }
            syncPinnedPersistence()
            updatePersistenceState()
            dockController.updatePinnedWindows(pinnedWindows)
        }
    }

    func beginReattachment(id: UUID) {
        guard let savedWindow = pinnedWindows.first(where: { $0.id == id && $0.availability == .needsReattachment }) else { return }
        Task { @MainActor in
            do {
                let candidates = try await windowDiscovery.allSessionWindowCandidates()
                let eligible = windowDiscovery.reattachableWindowCandidates(bundleIdentifier: savedWindow.bundleIdentifier)
                guard !eligible.isEmpty else {
                    toast.show(localized(.noCurrentWindows))
                    return
                }
                let savedItem = PersistedPinnedWindow(window: savedWindow)
                let appIcon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: savedWindow.bundleIdentifier)
                    .map { NSWorkspace.shared.icon(forFile: $0.path) }
                guard let selectedCandidate = Self.chooseWindowCandidate(
                    eligible,
                    language: configuration.language,
                    icon: appIcon
                ) else { return }
                guard WindowReattachmentResolver.canReattach(selectedCandidate, to: savedItem, among: candidates),
                      windowDiscovery.isCurrent(selectedCandidate),
                      !pinnedWindows.contains(where: {
                        $0.id != savedWindow.id &&
                            $0.runtimeWindowID == selectedCandidate.windowID &&
                            $0.processIdentifier == selectedCandidate.processIdentifier &&
                            $0.bundleIdentifier == selectedCandidate.bundleIdentifier
                      }),
                      let index = pinnedWindows.firstIndex(where: { $0.id == id })
                else {
                    toast.show(localized(.alreadyPinnedOrUnavailable))
                    return
                }
                pinnedWindows[index].reattach(to: selectedCandidate)
                syncPinnedPersistence()
                updatePersistenceState()
                dockController.updatePinnedWindows(pinnedWindows)
            } catch {
                toast.show(localized(.listWindowsFailed))
            }
        }
    }

    func copyDiagnosticsWithConsent() {
        let alert = NSAlert()
        alert.messageText = localized(.copyDiagnosticsTitle)
        alert.informativeText = localized(.copyDiagnosticsMessage)
        alert.addButton(withTitle: localized(.copyDiagnosticsConfirm))
        alert.addButton(withTitle: localized(.cancel))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let report = DiagnosticsReport.make(
            windows: pinnedWindows,
            operatingSystemVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            applicationVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development"
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report.text, forType: .string)
    }

    func retryPinnedWindow(id: UUID) {
        guard let index = pinnedWindows.firstIndex(where: { $0.id == id }) else { return }
        let pinnedWindow = pinnedWindows[index]
        guard let processIdentifier = pinnedWindow.processIdentifier,
              windowDiscovery.isProcessRunning(processIdentifier),
              windowDiscovery.isCurrent(WindowCandidate(
                windowID: pinnedWindow.runtimeWindowID ?? 0,
                processIdentifier: processIdentifier,
                bundleIdentifier: pinnedWindow.bundleIdentifier,
                title: pinnedWindow.title,
                ownerName: nil,
                bounds: pinnedWindow.bounds ?? .zero
              ))
        else {
            activationErrorMessage = localized(.unavailableWindow)
            dockController.setActivationError(message: activationErrorMessage, requiresAccessibility: false)
            return
        }
        pinnedWindows[index].availability = .available
        activationErrorMessage = nil
        dockController.updatePinnedWindows(pinnedWindows)
    }

    func activate(_ window: PinnedWindow) {
        activationErrorMessage = nil
        activationRequiresAccessibility = false
        dockController.setActivationError(message: nil, requiresAccessibility: false)
        Task { @MainActor in
            do {
                try await windowActivation.activate(window)
            } catch WindowServiceError.accessibilityDenied {
                let message = localized(.activationAccessibilityRequired)
                activationErrorMessage = message
                activationRequiresAccessibility = true
                dockController.setActivationError(message: message, requiresAccessibility: true)
            } catch {
                let message = localized(.unavailableWindow)
                activationErrorMessage = message
                activationRequiresAccessibility = false
                if let index = pinnedWindows.firstIndex(where: { $0.id == window.id }) {
                    let processRunning = windowDiscovery.isProcessRunning(window.processIdentifier ?? -1)
                    pinnedWindows[index].availability = PinnedWindowAvailabilityResolver.resolve(
                        isProcessRunning: processRunning,
                        isWindowCurrent: false
                    )
                    dockController.updatePinnedWindows(pinnedWindows)
                }
                dockController.setActivationError(message: message, requiresAccessibility: false)
            }
        }
    }

    func showSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(environment: self)
        }
        settingsWindowController?.showSettings()
    }

    func shutdown() {
        pinnedWindowMonitorTask?.cancel()
        pinnedWindowMonitorTask = nil
        permissionStatusRefreshTask?.cancel()
        permissionStatusRefreshTask = nil
        pinningWasRequested = false
        dragMonitor.stop()
        windowObservation.stop()
        Task { await windowCapture.stopPreview() }
        dockController.close()
        settingsWindowController?.close()
        settingsWindowController = nil
        if let previousApplicationToken {
            NSWorkspace.shared.notificationCenter.removeObserver(previousApplicationToken)
            self.previousApplicationToken = nil
        }
    }

    private func startPreview(for window: PinnedWindow, onFrame: @escaping (CGImage?) -> Void) {
        Task { @MainActor in
            do {
                try await windowCapture.startPreview(for: window, onFrame: onFrame)
            } catch {
                onFrame(nil)
            }
        }
    }

    private func capturePinnedSnapshot(for window: PinnedWindow, onFrame: @escaping (CGImage?) -> Void) {
        Task { @MainActor in
            do {
                onFrame(try await windowCapture.captureStill(for: window))
            } catch {
                onFrame(nil)
            }
        }
    }

    private func pin(_ candidate: WindowCandidate, insertionIndex: Int? = nil) -> WindowPinResult {
        let result = WindowPinResultResolver.resolve(
            candidate,
            against: pinnedWindows,
            isCurrent: windowDiscovery.isCurrent(candidate)
        )
        guard result == .pinned else { return result }
        let pinnedWindow = PinnedWindow(candidate: candidate)
        if let insertionIndex {
            pinnedWindows = PinnedWindowOrder.inserting(pinnedWindow, into: pinnedWindows, at: insertionIndex)
        } else {
            pinnedWindows.append(pinnedWindow)
        }
        syncPinnedPersistence()
        updatePersistenceState()
        dockController.updatePinnedWindows(pinnedWindows)
        restorePinnedWindowPosition(candidate)
        if configuration.previewMode == .pinnedSnapshot {
            dockController.captureSnapshotForPinnedWindow(pinnedWindow)
        }
        return .pinned
    }

    private func handleDragLocation(_ point: CGPoint, candidate: WindowCandidate?) {
        dockController.updateTargetDisplay(atCoreGraphicsPoint: point)
        dockController.updateDropInsertion(atCoreGraphicsPoint: point, candidate: candidate)
    }

    private func restorePinnedWindowPosition(_ candidate: WindowCandidate) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            guard await windowDiscovery.restoreWindowPosition(candidate) else {
                activationErrorMessage = localized(.restorePositionFailed)
                dockController.setActivationError(message: activationErrorMessage, requiresAccessibility: false)
                return
            }
        }
    }

    private func handleWindowLifecycle(_ event: WindowLifecycleEvent) {
        switch event {
        case let .processTerminated(processIdentifier, _):
            for index in pinnedWindows.indices where pinnedWindows[index].processIdentifier == processIdentifier {
                pinnedWindows[index].availability = .ownerTerminated
            }
            if pinnedWindows.contains(where: { $0.processIdentifier == processIdentifier && $0.id == dockController.activePreviewWindowID }) {
                dockController.stopActivePreview()
            }
        case let .workspaceChanged(processIdentifier, bundleIdentifier):
            for index in pinnedWindows.indices {
                guard WindowLifecycleRefreshPolicy.shouldRevalidate(
                    pinnedProcessIdentifier: pinnedWindows[index].processIdentifier,
                    pinnedBundleIdentifier: pinnedWindows[index].bundleIdentifier,
                    eventProcessIdentifier: processIdentifier,
                    eventBundleIdentifier: bundleIdentifier
                )
                else { continue }
                guard let pid = pinnedWindows[index].processIdentifier,
                      let windowID = pinnedWindows[index].runtimeWindowID
                else { continue }
                let candidate = WindowCandidate(
                    windowID: windowID,
                    processIdentifier: pid,
                    bundleIdentifier: pinnedWindows[index].bundleIdentifier,
                    title: pinnedWindows[index].title,
                    ownerName: nil,
                    bounds: pinnedWindows[index].bounds ?? .zero
                )
                pinnedWindows[index].availability = PinnedWindowAvailabilityResolver.resolve(
                    isProcessRunning: windowDiscovery.isProcessRunning(pid),
                    isWindowCurrent: windowDiscovery.isCurrent(candidate)
                )
                if pinnedWindows[index].availability != .available,
                   pinnedWindows[index].id == dockController.activePreviewWindowID {
                    dockController.stopActivePreview()
                }
            }
        }
        dockController.updatePinnedWindows(pinnedWindows)
        updatePersistenceState()
        autoReattachUnambiguousSavedWindows()
    }

    private func syncPinnedPersistence() {
        dockStore.replaceAll(with: pinnedWindows)
    }

    private func updatePersistenceState() {
        isPinnedPersistenceEnabled = dockStore.isPersistenceEnabled
        pendingReattachmentCount = pinnedWindows.filter { $0.availability == .needsReattachment }.count
    }

    private func localized(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: configuration.language)
    }

    private static func chooseWindowCandidate(
        _ candidates: [WindowCandidate],
        language: DockLanguage,
        icon: NSImage?
    ) -> WindowCandidate? {
        guard !candidates.isEmpty else { return nil }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        if let icon {
            alert.icon = icon
        }
        alert.messageText = DockStrings.text(.chooseWindowTitle, language: language)
        alert.informativeText = DockStrings.text(.chooseWindowMessage, language: language)
        let selector = NSPopUpButton(frame: CGRect(x: 0, y: 0, width: 320, height: 26), pullsDown: false)
        for (candidateIndex, candidate) in candidates.enumerated() {
            let name = candidate.title.flatMap { $0.isEmpty ? nil : $0 } ?? DockStrings.text(.untitled, language: language)
            let dimensions = "\(Int(candidate.bounds.width)) × \(Int(candidate.bounds.height))"
            let number = String(format: DockStrings.text(.windowNumber, language: language), candidateIndex + 1)
            selector.addItem(withTitle: "\(number) — \(name) — \(dimensions)")
        }
        alert.accessoryView = selector
        alert.addButton(withTitle: DockStrings.text(.restoreSelectedWindow, language: language))
        alert.addButton(withTitle: DockStrings.text(.cancel, language: language))
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let index = selector.indexOfSelectedItem
        guard candidates.indices.contains(index) else { return nil }
        return candidates[index]
    }
}
