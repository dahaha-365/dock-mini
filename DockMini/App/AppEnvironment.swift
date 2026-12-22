import AppKit
import os
import SwiftUI

@MainActor
final class AppEnvironment: ObservableObject {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "pinned-content")
    @Published var configuration = DockConfiguration()
    @Published private(set) var pinnedWindows: [PinnedWindow] = []
    @Published private(set) var dragMonitorStatus: DragMonitorStatus = .stopped
    @Published private(set) var isPinnedPersistenceEnabled = false
    @Published private(set) var pendingReattachmentCount = 0
    @Published private(set) var pinShortcutRegistration: GlobalHotKeyRegistrationState = .registered
    @Published private(set) var launchAtLoginState: LaunchAtLoginState = .disabled
    @Published private(set) var launchAtLoginFailed = false

    var isInputMonitoringAuthorized: Bool { permissionCoordinator.isInputMonitoringAuthorized }
    var isAccessibilityAuthorized: Bool { permissionCoordinator.isAccessibilityAuthorized }
    var isScreenRecordingAuthorized: Bool { permissionCoordinator.isScreenRecordingAuthorized }
    var permissionPromptHint: PrivacySettingsPane? { permissionCoordinator.promptHint }

    let dockController: DockController
    var permissionManager: PermissionManaging
    let permissionCoordinator: PermissionCoordinator
    let launchAtLogin: LaunchAtLoginManaging
    private let toast = ToastPresenter()
    private var settingsWindowController: SettingsWindowController?
    private let windowDiscovery: WindowDiscovering
    private let windowActivation: WindowActivating
    private let dragMonitor: WindowDragMonitoring
    private let windowCapture: WindowCapturing
    private let windowObservation: WindowObserving
    private let dockStore: DockStore
    private let configurationStore: ConfigurationStore
    private let axApplicationCache: AXApplicationCache
    private let globalHotKey = GlobalHotKeyService()
    private let processIdentifier = Int32(ProcessInfo.processInfo.processIdentifier)
    private var pinningWasRequested = false
    private var previousApplicationToken: NSObjectProtocol?
    private var previousFrontmostProcessIdentifier: Int32?
    private var refreshCoordinator: PinnedContentRefreshCoordinator!
    /// Whether a pass that binds saved entries automatically is still reading the window list.
    private var isAutoReattaching = false
    /// Chooser shown when an entry has to be bound to a window by hand. Tests inject their own, so the
    /// modal alert does not block them.
    var chooseWindow: @MainActor ([WindowCandidate], DockLanguage, NSImage?) -> WindowCandidate? = AppEnvironment.chooseWindowCandidate

    init(
        windowDiscovery injectedDiscovery: WindowDiscovering? = nil,
        windowActivation injectedActivation: WindowActivating? = nil,
        dragMonitor injectedDragMonitor: WindowDragMonitoring? = nil,
        windowCapture injectedCapture: WindowCapturing? = nil,
        windowObservation injectedObservation: WindowObserving? = nil,
        permissionManager injectedPermissionManager: PermissionManaging? = nil,
        dockStore injectedDockStore: DockStore? = nil,
        launchAtLogin injectedLaunchAtLogin: LaunchAtLoginManaging? = nil,
        axApplicationCache: AXApplicationCache = .shared
    ) {
        let permissionManager = injectedPermissionManager ?? PermissionManager()
        self.permissionManager = permissionManager
        self.permissionCoordinator = PermissionCoordinator(permissionManager: permissionManager)
        self.launchAtLogin = injectedLaunchAtLogin ?? LaunchAtLoginService()
        self.dockController = DockController()
        self.axApplicationCache = axApplicationCache
        let windowDiscovery = injectedDiscovery
            ?? WindowDiscoveryService(axApplicationCache: axApplicationCache)
        self.windowDiscovery = windowDiscovery
        self.windowActivation = injectedActivation
            ?? WindowActivationService(windowDiscovery: windowDiscovery, axApplicationCache: axApplicationCache)
        self.dragMonitor = injectedDragMonitor ?? WindowDragMonitor()
        self.windowCapture = injectedCapture ?? WindowCaptureService()
        self.windowObservation = injectedObservation ?? WindowObservationService()
        self.dockStore = injectedDockStore ?? DockStore()
        self.configurationStore = ConfigurationStore()
        if let savedConfiguration = configurationStore.load() {
            configuration = savedConfiguration
        }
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
        permissionCoordinator.onPinningPermissionChanged = { [weak self] in
            self?.refreshWindowPinningPermission()
        }
        permissionCoordinator.onWillOpenExternalSettings = { [weak self] in
            self?.settingsWindowController?.prepareForExternalApplication()
        }
        permissionCoordinator.onSettingsOpenFailed = { [weak self] pane in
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
            self.configurationStore.save(configuration)
        }
        globalHotKey.onRegistrationChange = { [weak self] state in
            self?.pinShortcutRegistration = state
        }
        dockController.onPinningStatusNotice = { [weak self] status in
            self?.showPinningStatusNotice(status)
        }
        dockController.onChooseReattachment = { [weak self] window in
            self?.beginReattachment(id: window.id)
        }
        refreshCoordinator = PinnedContentRefreshCoordinator { [weak self] in
            await self?.performPinnedContentRefresh() ?? false
        }
        dockController.onPanelRevealed = { [weak self] in
            self?.refreshCoordinator.startCadence()
            self?.refreshCoordinator.refresh()
        }
        dockController.onPanelHidden = { [weak self] in
            self?.refreshCoordinator.stopCadence()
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
        configurationStore.save(validated)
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
                return await self.windowDiscovery.candidate(at: point, excludingProcessID: self.processIdentifier)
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
                // The drop validates the window once and pins from that result; the monitor does not
                // enumerate the session again.
                return await self.pin(candidate, insertionIndex: insertionIndex)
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
        permissionCoordinator.refreshStatuses()
    }

    private func presentSettingsOpenFailure(_ pane: PrivacySettingsPane) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = localized(.dockMini)
        alert.informativeText = String(format: localized(.settingsOpenFailed), localized(pane.labelKey))
        alert.runModal()
    }

    func requestInputMonitoringPermission() {
        permissionCoordinator.requestInputMonitoring()
    }

    func requestAccessibilityPermission() {
        permissionCoordinator.requestAccessibility()
    }

    func requestScreenRecordingPermission() {
        permissionCoordinator.requestScreenRecording()
    }

    func refreshPermissionStatusAndRetry() {
        launchAtLoginState = launchAtLogin.state
        permissionCoordinator.refreshStatuses()
        refreshWindowPinningPermission()
    }

    func openInputMonitoringSettings() {
        permissionCoordinator.openInputMonitoringSettings()
    }

    func openAccessibilitySettings() {
        permissionCoordinator.openAccessibilitySettings()
    }

    func openScreenRecordingSettings() {
        permissionCoordinator.openScreenRecordingSettings()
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
        permissionCoordinator.startStatusRefresh()
        settingsWindowController?.restoreAfterExternalApplication()
        guard pinningWasRequested else { return }
        startWindowPinning()
    }

    /// Refreshes pinned window titles, bounds and availability from a single shared window snapshot.
    ///
    /// The dock panel and the menu bar ask for this as they open, so the content is current when the
    /// user looks at it while an idle Dock Mini stays quiet. The window list is enumerated once per
    /// pass and matched against every pinned window, instead of once per pinned window.
    func refreshPinnedContent(force: Bool = false, completion: (() -> Void)? = nil) {
        refreshCoordinator.refresh(force: force, completion: completion)
    }

    /// Runs one refresh pass against a single shared window snapshot. It returns whether the content
    /// should stay marked stale, i.e. an entry is still waiting for a starting application's window.
    private func performPinnedContentRefresh() async -> Bool {
        // Only saved entries that need a new window are re-bound, so the Accessibility lookups that
        // map app windows to real windows are requested for those apps alone.
        let reattachBundleIdentifiers = Set(
            pinnedWindows
                .filter { $0.availability.needsWindowBinding }
                .map(\.bundleIdentifier)
        ).filter { !$0.isEmpty }
        let snapshot = await windowDiscovery.windowSnapshot(forBundleIdentifiers: Array(reattachBundleIdentifiers))
        let update = applyPinnedContent(snapshot: snapshot)
        var changed = update.changed
        changed = await refreshHiddenTitles(update.titleLookups) || changed
        changed = reattachSavedWindowsAutomatically(using: snapshot) || changed
        if changed {
            dockController.updatePinnedWindows(pinnedWindows)
            updatePersistenceState()
        }
        logger.debug("Pinned content refreshed from \(snapshot.allCandidates.count) window candidates")
        return waitsForWindowOfStartingApplication(snapshot: snapshot)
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
    ///
    /// Every entry that still carries a runtime identity is resolved again, not only the available
    /// ones: an entry that was marked unavailable may refer to a window that exists again, and an
    /// entry whose application recreated its window follows the window that keeps its title.
    private func applyPinnedContent(snapshot: WindowRefreshSnapshot) -> (changed: Bool, titleLookups: [(index: Int, candidate: WindowCandidate)]) {
        var changed = false
        var titleLookups: [(index: Int, candidate: WindowCandidate)] = []
        for index in pinnedWindows.indices {
            guard pinnedWindows[index].availability != .needsReattachment,
                  let processIdentifier = pinnedWindows[index].processIdentifier,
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
        guard permissionManager.accessibilityAuthorized() else {
            toast.show(localized(.activeWindowAccessibilityRequired), level: .error)
            return
        }
        guard let targetProcessIdentifier = previousFrontmostProcessIdentifier else {
            toast.show(localized(.noActiveAppWindow), level: .warning)
            return
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            // The window list and the Accessibility attributes of the application are read off the
            // main actor, so the hot key never blocks the UI.
            guard let candidate = await self.windowDiscovery.frontmostWindowCandidate(
                processIdentifier: targetProcessIdentifier,
                excludingProcessID: self.processIdentifier
            ) else {
                self.toast.show(self.localized(.noActiveAppWindow), level: .warning)
                return
            }
            let result = await self.pin(candidate)
            if result == .alreadyPinned {
                self.toast.show(self.localized(.alreadyPinned), level: .warning)
            } else if result == .stale {
                self.toast.show(self.localized(.activeWindowChanged), level: .warning)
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
        let waiting = pinnedWindows.filter { $0.availability.needsWindowBinding }
        guard !waiting.isEmpty else { return }
        // A pass that is already reading the window list serves this request: without the guard the
        // entries are still waiting while that pass runs, so a second pass would enumerate again.
        guard !isAutoReattaching else { return }
        isAutoReattaching = true
        let bundleIdentifiers = Set(waiting.map(\.bundleIdentifier)).filter { !$0.isEmpty }
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isAutoReattaching = false }
            let snapshot = await self.windowDiscovery.windowSnapshot(forBundleIdentifiers: Array(bundleIdentifiers))
            guard self.reattachSavedWindowsAutomatically(using: snapshot) else { return }
            self.syncPinnedPersistence()
            self.updatePersistenceState()
            self.dockController.updatePinnedWindows(self.pinnedWindows)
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
        Task { @MainActor [weak self] in
            await self?.performReattachment(id: id)
        }
    }

    /// Binds an entry to a window the user picks.
    ///
    /// Every entry that is not bound to a current window can be bound by hand, including an entry
    /// whose application recreated its window. The window list is read off the main actor, so the
    /// panel stays responsive while the app's windows are resolved.
    private func performReattachment(id: UUID) async {
        guard let requested = pinnedWindows.first(where: { $0.id == id && $0.availability != .available }) else { return }
        let snapshot = await windowDiscovery.windowSnapshot(forBundleIdentifiers: [requested.bundleIdentifier])
        // The entry may have been bound, removed or changed while the window list was read.
        guard let savedWindow = pinnedWindows.first(where: { $0.id == id && $0.availability != .available }) else { return }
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
        guard let selectedCandidate = chooseWindow(
            eligible,
            configuration.language,
            appIcon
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
        guard let processIdentifier = pinnedWindow.processIdentifier else {
            toast.show(localized(.unavailableWindow), level: .error)
            return
        }
        let candidate = WindowCandidate(
            windowID: pinnedWindow.runtimeWindowID ?? 0,
            processIdentifier: processIdentifier,
            bundleIdentifier: pinnedWindow.bundleIdentifier,
            title: pinnedWindow.title,
            ownerName: nil,
            bounds: pinnedWindow.bounds ?? .zero
        )
        Task { @MainActor [weak self] in
            guard let self else { return }
            let isProcessRunning = self.windowDiscovery.isProcessRunning(processIdentifier)
            guard isProcessRunning, await self.windowDiscovery.isCurrent(candidate) else {
                if isProcessRunning {
                    // The application runs but the window the entry referred to is gone. The entry
                    // can be bound to one of the application's windows by hand, which is more useful
                    // than reporting a failure the user cannot act on.
                    await self.performReattachment(id: id)
                } else {
                    self.toast.show(self.localized(.unavailableWindow), level: .error)
                }
                return
            }
            guard let currentIndex = self.pinnedWindows.firstIndex(where: { $0.id == id }) else { return }
            self.pinnedWindows[currentIndex].availability = .available
            self.dockController.updatePinnedWindows(self.pinnedWindows)
        }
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
        permissionCoordinator.shutdown()
        refreshCoordinator.shutdown()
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

    deinit {
        // An explicit shutdown() is still the owner's contract; this is a backstop for the workspace
        // observer, which must not outlive the environment.
        if let previousApplicationToken {
            NSWorkspace.shared.notificationCenter.removeObserver(previousApplicationToken)
        }
    }

    private func startPreview(for window: PinnedWindow, onFrame: @escaping (CGImage?, WindowServiceError?) -> Void) {
        Task { @MainActor in
            do {
                try await windowCapture.startPreview(for: window, onFrame: onFrame)
            } catch {
                let error = error as? WindowServiceError
                // A window that is not on screen produces no live frames, but the window server still
                // keeps its last content, which a still capture can read. The preview shows that image
                // and reports that the window is not on screen, so the panel can say so next to it.
                if error == .windowNotVisible, let still = try? await windowCapture.captureStill(for: window) {
                    onFrame(still, .windowNotVisible)
                } else {
                    onFrame(nil, error)
                }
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

    /// Pins a window after validating that its runtime identity is still current. The session window list
    /// is read off the main actor, so a drop never stalls the pointer or the panel.
    private func pin(_ candidate: WindowCandidate, insertionIndex: Int? = nil) async -> WindowPinResult {
        let result = WindowPinResultResolver.resolve(
            candidate,
            against: pinnedWindows,
            isCurrent: await windowDiscovery.isCurrent(candidate)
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
            axApplicationCache.remove(processIdentifier: processIdentifier)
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
            refreshCoordinator.markStale()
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
    var testPinnedContentNeedsRefresh: Bool { refreshCoordinator.testIsStale }
#endif
}
