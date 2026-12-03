import AppKit
import os
import SwiftUI

@MainActor
final class AppEnvironment: ObservableObject {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "pinned-content")
    @Published var configuration = DockConfiguration()
    @Published private(set) var pinnedWindows: [PinnedWindow] = []
    @Published private(set) var dragMonitorStatus: DragMonitorStatus = .stopped
    @Published private(set) var isInputMonitoringAuthorized = false
    @Published private(set) var isAccessibilityAuthorized = false
    @Published private(set) var isScreenRecordingAuthorized = false
    @Published private(set) var isPinnedPersistenceEnabled = false
    @Published private(set) var pendingReattachmentCount = 0
    @Published private(set) var isPinShortcutConflicting = false
    @Published private(set) var permissionPromptHint: PrivacySettingsPane?
    @Published private(set) var launchAtLoginState: LaunchAtLoginState = .disabled
    @Published private(set) var launchAtLoginFailed = false

    let dockController: DockController
    var permissionManager: PermissionManaging
    let launchAtLogin: LaunchAtLoginManaging
    private let toast = ToastPresenter()
    private var settingsWindowController: SettingsWindowController?
    private let windowDiscovery: WindowDiscovering
    private let windowActivation: WindowActivating
    private let dragMonitor: WindowDragMonitoring
    private let windowCapture: WindowCapturing
    private let windowObservation: WindowObserving
    private let dockStore: DockStore
    private let globalHotKey = GlobalHotKeyService()
    private let processIdentifier = Int32(ProcessInfo.processInfo.processIdentifier)
    private var pinningWasRequested = false
    private var previousApplicationToken: NSObjectProtocol?
    private var previousFrontmostProcessIdentifier: Int32?
    private var permissionStatusRefreshTask: Task<Void, Never>?
    private var permissionPromptHintTask: Task<Void, Never>?
    /// Pinned window titles, bounds and availability are refreshed when the dock panel is revealed or
    /// the menu bar opens, not on a background timer, so an idle Dock Mini does not enumerate windows.
    private var pinnedContentNeedsRefresh = true
    private var isRefreshingPinnedContent = false
    private var pinnedContentRefreshRequested = false
    private var pinnedContentRefreshCompletions: [() -> Void] = []
    private var lastPinnedContentRefresh: Date?
    /// Refresh cadence used while the dock panel stays visible, so a permanently shown panel still
    /// shows current titles without polling the window list in the background.
    private var pinnedContentCadenceTask: Task<Void, Never>?
    private static let pinnedContentCadenceInterval: Duration = .seconds(10)

    init(
        windowDiscovery injectedDiscovery: WindowDiscovering? = nil,
        windowActivation injectedActivation: WindowActivating? = nil,
        dragMonitor injectedDragMonitor: WindowDragMonitoring? = nil,
        windowCapture injectedCapture: WindowCapturing? = nil,
        windowObservation injectedObservation: WindowObserving? = nil,
        permissionManager injectedPermissionManager: PermissionManaging? = nil,
        dockStore injectedDockStore: DockStore? = nil,
        launchAtLogin injectedLaunchAtLogin: LaunchAtLoginManaging? = nil
    ) {
        if let data = UserDefaults.standard.data(forKey: "dockMini.configuration"),
           let savedConfiguration = try? JSONDecoder().decode(DockConfiguration.self, from: data) {
            configuration = savedConfiguration.validated()
        }
        let permissionManager = injectedPermissionManager ?? PermissionManager()
        self.permissionManager = permissionManager
        self.launchAtLogin = injectedLaunchAtLogin ?? LaunchAtLoginService()
        self.dockController = DockController()
        let windowDiscovery = injectedDiscovery ?? WindowDiscoveryService()
        self.windowDiscovery = windowDiscovery
        self.windowActivation = injectedActivation ?? WindowActivationService(windowDiscovery: windowDiscovery)
        self.dragMonitor = injectedDragMonitor ?? WindowDragMonitor()
        self.windowCapture = injectedCapture ?? WindowCaptureService()
        self.windowObservation = injectedObservation ?? WindowObservationService()
        self.dockStore = injectedDockStore ?? DockStore()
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
            pinnedWindows = PinnedWindowOrder.restored(dockStore.items)
            pendingReattachmentCount = pinnedWindows.count
        }
        dockController.onActivateWindow = { [weak self] window in
            self?.activate(window)
        }
        dockController.onOpenAccessibilitySettings = { [weak self] in
            self?.openAccessibilitySettings()
        }
        self.permissionManager.onSettingsOpenFailed = { [weak self] pane in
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
        dockController.onPinningStatusNotice = { [weak self] status in
            self?.showPinningStatusNotice(status)
        }
        dockController.onChooseReattachment = { [weak self] window in
            self?.beginReattachment(id: window.id)
        }
        dockController.onPanelRevealed = { [weak self] in
            self?.startPinnedContentCadence()
            self?.refreshPinnedContent()
        }
        dockController.onPanelHidden = { [weak self] in
            self?.stopPinnedContentCadence()
        }
        dockController.apply(configuration)
        dockController.updatePinnedWindows(pinnedWindows)
        globalHotKey.onPress = { [weak self] in self?.addFrontmostWindow() }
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
        autoReattachSavedWindows()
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
        autoReattachSavedWindows()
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

    /// Refreshes pinned window titles, bounds and availability from a single shared window snapshot.
    ///
    /// The dock panel and the menu bar ask for this as they open, so the content is current when the
    /// user looks at it while an idle Dock Mini stays quiet. The window list is enumerated once per
    /// pass and matched against every pinned window, instead of once per pinned window.
    func refreshPinnedContent(force: Bool = false, completion: (() -> Void)? = nil) {
        let now = Date()
        guard force || PinnedContentRefreshPolicy.shouldRefresh(
            isStale: pinnedContentNeedsRefresh,
            lastRefresh: lastPinnedContentRefresh,
            now: now
        ) else {
            completion?()
            return
        }
        if let completion {
            pinnedContentRefreshCompletions.append(completion)
        }
        // A request that arrives while a pass runs is served by one follow-up pass afterwards.
        pinnedContentRefreshRequested = true
        guard !isRefreshingPinnedContent else { return }
        isRefreshingPinnedContent = true
        pinnedContentRefreshRequested = false
        Task { @MainActor [weak self] in
            await self?.performPinnedContentRefresh()
        }
    }

    /// Keeps the visible panel current with a slow cadence. It only runs while the panel is revealed,
    /// so a hidden panel never polls the window list.
    private func startPinnedContentCadence() {
        guard pinnedContentCadenceTask == nil else { return }
        pinnedContentCadenceTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Self.pinnedContentCadenceInterval)
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                self.refreshPinnedContent()
            }
        }
    }

    private func stopPinnedContentCadence() {
        pinnedContentCadenceTask?.cancel()
        pinnedContentCadenceTask = nil
    }

    private func performPinnedContentRefresh() async {
        // Only saved entries that need a new window are re-bound, so the Accessibility lookups that
        // map app windows to real windows are requested for those apps alone.
        let reattachBundleIdentifiers = Set(
            pinnedWindows
                .filter { $0.availability.needsWindowBinding }
                .map(\.bundleIdentifier)
        ).filter { !$0.isEmpty }
        let snapshot = windowDiscovery.windowSnapshot(forBundleIdentifiers: Array(reattachBundleIdentifiers))
        let update = applyPinnedContent(snapshot: snapshot)
        var changed = update.changed
        changed = await refreshHiddenTitles(update.titleLookups) || changed
        changed = reattachSavedWindowsAutomatically(using: snapshot) || changed
        if changed {
            dockController.updatePinnedWindows(pinnedWindows)
            updatePersistenceState()
        }
        logger.debug("Pinned content refreshed from \(snapshot.allCandidates.count) window candidates")
        pinnedContentNeedsRefresh = waitsForWindowOfStartingApplication(snapshot: snapshot)
        lastPinnedContentRefresh = Date()
        isRefreshingPinnedContent = false
        let completions = pinnedContentRefreshCompletions
        pinnedContentRefreshCompletions.removeAll()
        completions.forEach { $0() }
        if pinnedContentRefreshRequested {
            pinnedContentRefreshRequested = false
            refreshPinnedContent(force: true)
        }
    }

    /// Whether an entry waits for a window that its application has not created yet.
    ///
    /// An application that is starting up shows no window in its first moments. The entry stays
    /// unresolved until that window appears, so the content stays stale and the binding is retried
    /// when the panel is revealed again. An application that does not run at all is not waited
    /// for: its launch marks the content as stale.
    private func waitsForWindowOfStartingApplication(snapshot: WindowRefreshSnapshot) -> Bool {
        pinnedWindows.contains { entry in
            guard entry.availability.needsWindowBinding else { return false }
            guard snapshot.reattachableCandidates(for: entry.bundleIdentifier).isEmpty else { return false }
            return windowDiscovery.isApplicationRunning(bundleIdentifier: entry.bundleIdentifier)
        }
    }

    /// Updates the stored title, bounds and availability of every pinned window from one snapshot.
    /// Membership is not altered here. Windows whose title CoreGraphics hides are reported for a
    /// separate Accessibility lookup.
    private func applyPinnedContent(snapshot: WindowRefreshSnapshot) -> (changed: Bool, titleLookups: [(index: Int, candidate: WindowCandidate)]) {
        var changed = false
        var titleLookups: [(index: Int, candidate: WindowCandidate)] = []
        for index in pinnedWindows.indices {
            guard pinnedWindows[index].availability != .needsReattachment,
                  let processIdentifier = pinnedWindows[index].processIdentifier
            else { continue }
            guard pinnedWindows[index].availability == .available,
                  let runtimeWindowID = pinnedWindows[index].runtimeWindowID
            else { continue }
            let stored = WindowCandidate(
                windowID: runtimeWindowID,
                processIdentifier: processIdentifier,
                bundleIdentifier: pinnedWindows[index].bundleIdentifier,
                title: pinnedWindows[index].title,
                ownerName: nil,
                bounds: pinnedWindows[index].bounds ?? .zero
            )
            let current = WindowCandidateResolver.matchingRuntimeIdentity(
                of: stored,
                among: snapshot.allCandidates
            )
            // Identity is the window ID, process and app; the title may change while the window stays the same.
            if let current {
                // Keep the last known title when neither source reports one, rather than falling back to the app name.
                if let title = current.title {
                    if title != pinnedWindows[index].title {
                        pinnedWindows[index].title = title
                        changed = true
                    }
                } else {
                    titleLookups.append((index, current))
                }
                if pinnedWindows[index].bounds != current.bounds {
                    pinnedWindows[index].bounds = current.bounds
                    changed = true
                }
            }
            let availability = PinnedWindowAvailabilityResolver.resolve(
                isProcessRunning: windowDiscovery.isProcessRunning(processIdentifier),
                isWindowCurrent: current != nil
            )
            if pinnedWindows[index].availability != availability {
                pinnedWindows[index].availability = availability
                changed = true
            }
            guard availability != .available else { continue }
            // The application recreated its window, so the entry has a new identity. The window of
            // the same application that still carries its title is the one the entry belongs to, so
            // the entry is bound to it again instead of asking the user to choose a window.
            guard let rebound = WindowCandidateResolver.reboundCandidate(
                for: pinnedWindows[index],
                among: snapshot.allCandidates
            ) else { continue }
            pinnedWindows[index].reattach(to: rebound)
            changed = true
        }
        return (changed, titleLookups)
    }

    /// Titles that CoreGraphics hides are read through Accessibility, which costs a round trip per
    /// app. The lookups are independent, so they run concurrently instead of awaiting one by one.
    private func refreshHiddenTitles(_ lookups: [(index: Int, candidate: WindowCandidate)]) async -> Bool {
        let validLookups = lookups.filter { $0.index < pinnedWindows.count }
        guard !validLookups.isEmpty else { return false }
        return await withTaskGroup(of: (Int, String?)?.self) { group in
            for lookup in validLookups {
                group.addTask { [weak self] in
                    let title = await self?.windowDiscovery.liveTitle(for: lookup.candidate)
                    return title.map { (lookup.index, $0) }
                }
            }
            var changed = false
            for await result in group {
                guard let result else { continue }
                let (index, title) = result
                guard index < pinnedWindows.count, title != pinnedWindows[index].title else { continue }
                pinnedWindows[index].title = title
                changed = true
            }
            return changed
        }
    }

    func removePinnedWindow(id: UUID) {
        pinnedWindows.removeAll { $0.id == id }
        dockStore.remove(id: id)
        updatePersistenceState()
        dockController.updatePinnedWindows(pinnedWindows)
        if pinnedWindows.isEmpty {
            toast.hide()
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

    /// Pins the window of the app that was in front. Every successful pin reports a success toast.
    func addFrontmostWindow() {
        Task { @MainActor in
            guard permissionManager.accessibilityAuthorized() else {
                toast.show(localized(.activeWindowAccessibilityRequired), level: .error)
                return
            }
            guard let targetProcessIdentifier = previousFrontmostProcessIdentifier,
                  let candidate = windowDiscovery.frontmostWindowCandidate(
                    processIdentifier: targetProcessIdentifier,
                    excludingProcessID: processIdentifier
                  ) else {
                toast.show(localized(.noActiveAppWindow), level: .warning)
                return
            }
            let result = pin(candidate)
            if result == .alreadyPinned {
                toast.show(localized(.alreadyPinned), level: .warning)
            } else if result == .stale {
                toast.show(localized(.activeWindowChanged), level: .warning)
            }
        }
    }

    func setPinnedPersistenceEnabled(_ enabled: Bool) {
        guard enabled != isPinnedPersistenceEnabled else { return }
        if enabled {
            dockStore.enable(with: pinnedWindows)
            if pinnedWindows.isEmpty {
                pinnedWindows = PinnedWindowOrder.restored(dockStore.items)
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

    /// Binds restored entries automatically when the window of their application is unambiguous.
    /// Several candidate windows stay unresolved so the user chooses; titles are never used for
    /// matching when they are ambiguous.
    func autoReattachSavedWindows() {
        Task { @MainActor in
            let waiting = pinnedWindows.filter { $0.availability.needsWindowBinding }
            guard !waiting.isEmpty else { return }
            let bundleIdentifiers = Set(waiting.map(\.bundleIdentifier)).filter { !$0.isEmpty }
            let snapshot = windowDiscovery.windowSnapshot(forBundleIdentifiers: Array(bundleIdentifiers))
            guard reattachSavedWindowsAutomatically(using: snapshot) else { return }
            syncPinnedPersistence()
            updatePersistenceState()
            dockController.updatePinnedWindows(pinnedWindows)
        }
    }

    /// Rebinds saved entries whose application shows an unambiguous window again.
    ///
    /// An application that was restarted creates a new window, so the entry cannot be matched by
    /// its runtime identity any more. The entry follows the window the application shows again when
    /// that window is unambiguous, and stays unresolved when several windows remain. The user then
    /// chooses a window for the entry.
    private func reattachSavedWindowsAutomatically(using snapshot: WindowRefreshSnapshot) -> Bool {
        var reboundCount = 0
        for savedWindow in pinnedWindows where savedWindow.availability.needsWindowBinding {
            let eligible = snapshot.reattachableCandidates(for: savedWindow.bundleIdentifier)
                .filter { !WindowPinResultResolver.isPinned($0, among: pinnedWindows) }
            // Every real window of the application, used to match the title of the entry.
            let appWindows = snapshot.allCandidates.filter {
                $0.bundleIdentifier == savedWindow.bundleIdentifier && WindowReattachmentResolver.isRealWindow($0)
            }
            guard let candidate = AutomaticReattachmentResolver.automaticCandidate(
                title: savedWindow.title,
                appWindows: appWindows,
                eligible: eligible
            ) else { continue }
            let savedItem = PersistedPinnedWindow(window: savedWindow)
            guard candidate.bundleIdentifier == savedWindow.bundleIdentifier,
                  WindowReattachmentResolver.canReattach(candidate, to: savedItem, among: snapshot.allCandidates),
                  snapshot.contains(candidate),
                  !WindowPinResultResolver.isPinned(candidate, among: pinnedWindows),
                  let index = pinnedWindows.firstIndex(where: { $0.id == savedWindow.id })
            else { continue }
            pinnedWindows[index].reattach(to: candidate)
            reboundCount += 1
        }
        if reboundCount > 0 {
            logger.debug("Bound \(reboundCount) entries to the windows of their applications again")
        }
        return reboundCount > 0
    }

    func beginReattachment(id: UUID) {
        guard let savedWindow = pinnedWindows.first(where: { $0.id == id && $0.availability.needsWindowBinding }) else { return }
        Task { @MainActor in
            let snapshot = windowDiscovery.windowSnapshot(forBundleIdentifiers: [savedWindow.bundleIdentifier])
            let candidates = snapshot.allCandidates
            let allEligible = snapshot.reattachableCandidates(for: savedWindow.bundleIdentifier)
            let eligible = allEligible.filter { !WindowPinResultResolver.isPinned($0, among: pinnedWindows) }
            guard !allEligible.isEmpty else {
                toast.show(localized(.noCurrentWindows), level: .warning)
                return
            }
            guard !eligible.isEmpty else {
                toast.show(localized(.alreadyPinnedOrUnavailable), level: .warning)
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
                  snapshot.contains(selectedCandidate),
                  !WindowPinResultResolver.isPinned(selectedCandidate, among: pinnedWindows),
                  let index = pinnedWindows.firstIndex(where: { $0.id == id })
            else {
                toast.show(localized(.alreadyPinnedOrUnavailable), level: .warning)
                return
            }
            pinnedWindows[index].reattach(to: selectedCandidate)
            syncPinnedPersistence()
            updatePersistenceState()
            dockController.updatePinnedWindows(pinnedWindows)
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
            toast.show(localized(.unavailableWindow), level: .error)
            return
        }
        pinnedWindows[index].availability = .available
        dockController.updatePinnedWindows(pinnedWindows)
    }

    func activate(_ window: PinnedWindow) {
        toast.hide()
        Task { @MainActor in
            do {
                try await windowActivation.activate(window)
            } catch WindowServiceError.accessibilityDenied {
                toast.show(localized(.activationAccessibilityRequired), level: .error)
            } catch let error as WindowServiceError where error == .windowNotActivatable {
                // The window still exists but the application cannot raise it right now, which is the
                // case for an inactive tab of a tabbed application. The item stays available.
                toast.show(localized(.windowNotActivatable), level: .warning)
            } catch {
                toast.show(localized(.unavailableWindow), level: .error)
                if let index = pinnedWindows.firstIndex(where: { $0.id == window.id }),
                   (error as? WindowServiceError)?.marksPinnedWindowUnavailable ?? true {
                    let processRunning = windowDiscovery.isProcessRunning(window.processIdentifier ?? -1)
                    pinnedWindows[index].availability = PinnedWindowAvailabilityResolver.resolve(
                        isProcessRunning: processRunning,
                        isWindowCurrent: false
                    )
                    dockController.updatePinnedWindows(pinnedWindows)
                }
            }
        }
    }

    /// Presents a drag monitor status as a toast. The dock panel itself shows no text.
    private func showPinningStatusNotice(_ status: DragMonitorStatus) {
        toast.show(
            status.localizedMessage(language: configuration.language),
            level: ToastLevel.level(for: status)
        )
    }

    func showSettings() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(environment: self)
        }
        settingsWindowController?.showSettings()
    }

    func shutdown() {
        permissionStatusRefreshTask?.cancel()
        permissionStatusRefreshTask = nil
        permissionPromptHintTask?.cancel()
        permissionPromptHintTask = nil
        stopPinnedContentCadence()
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

    private func startPreview(for window: PinnedWindow, onFrame: @escaping (CGImage?, WindowServiceError?) -> Void) {
        Task { @MainActor in
            do {
                try await windowCapture.startPreview(for: window, onFrame: onFrame)
            } catch {
                onFrame(nil, error as? WindowServiceError)
            }
        }
    }

    private func capturePinnedSnapshot(for window: PinnedWindow, onFrame: @escaping (CGImage?, WindowServiceError?) -> Void) {
        Task { @MainActor in
            do {
                onFrame(try await windowCapture.captureStill(for: window), nil)
            } catch {
                onFrame(nil, error as? WindowServiceError)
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
        // Every successful pin is reported, whichever way the window was pinned.
        let appName = candidate.ownerName ?? candidate.bundleIdentifier
        let title = candidate.title.flatMap { $0.isEmpty ? nil : $0 } ?? localized(.untitled)
        toast.show(String(format: localized(.windowPinnedToast), appName, title), level: .success)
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
                toast.show(localized(.restorePositionFailed), level: .error)
                return
            }
        }
    }

    private func handleWindowLifecycle(_ event: WindowLifecycleEvent) {
        switch event {
        case let .processTerminated(processIdentifier, _):
            // The window identity dies with the process (an app update or quit), so the item becomes a saved entry
            // for its app again. It can be re-bound when the app runs again, or the user can choose a window.
            AXApplicationCache.shared.remove(processIdentifier: processIdentifier)
            // Decide before the runtime identity is cleared: afterwards the process identifiers are
            // nil and the comparison could never match, leaving the capture session running.
            if TerminatedPreviewPolicy.shouldStopPreview(
                terminatedProcessIdentifier: processIdentifier,
                entries: pinnedWindows,
                activePreviewID: dockController.activePreviewWindowID
            ) {
                dockController.stopActivePreview()
            }
            for index in pinnedWindows.indices where pinnedWindows[index].processIdentifier == processIdentifier {
                pinnedWindows[index].processIdentifier = nil
                pinnedWindows[index].runtimeWindowID = nil
                pinnedWindows[index].availability = .needsReattachment
            }
            dockController.updatePinnedWindows(pinnedWindows)
            updatePersistenceState()
        case .workspaceChanged:
            // Enumerating windows is expensive, so an app switch only marks the content as stale.
            // The next reveal of the dock panel or opening of the menu bar refreshes titles, bounds
            // and availability from a single shared snapshot.
            pinnedContentNeedsRefresh = true
            logger.debug("Workspace change marked pinned content stale")
        }
    }

    private func syncPinnedPersistence() {
        dockStore.replaceAll(with: pinnedWindows)
    }

    private func updatePersistenceState() {
        isPinnedPersistenceEnabled = dockStore.isPersistenceEnabled
        pendingReattachmentCount = pinnedWindows.filter { $0.availability.needsWindowBinding }.count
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

#if DEBUG
    /// Test-only seeding of pinned window state without the drag/drop or hot-key entry points.
    func testSeedPinnedWindows(_ windows: [PinnedWindow]) {
        pinnedWindows = windows
        dockController.updatePinnedWindows(windows)
    }

    /// Test-only read of the on-demand refresh staleness flag.
    var testPinnedContentNeedsRefresh: Bool { pinnedContentNeedsRefresh }
#endif
}
