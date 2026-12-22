import AppKit
import CoreGraphics
import SwiftUI

@MainActor
final class DockController: ObservableObject {
    private var panel: DockPanel?
    private var screenObserverTokens: [NSObjectProtocol] = []
    private var targetScreen: NSScreen?
    private var configuration = DockConfiguration()
    private var pinnedWindows: [PinnedWindow] = []
    private var pinningStatus: DragMonitorStatus?
    private var previewPanel: WindowPreviewPanel?
    /// Whether the preview panel is currently on screen. The panel instance itself is reused.
    private var isPreviewPanelVisible = false
    /// Releases the preview panel after it has been idle.
    private var previewPanelReclaimTask: Task<Void, Never>?
    /// True while a pinned item is being dragged inside the panel.
    private var isDraggingItem = false
    private static let previewPanelIdleTimeout: Duration = .seconds(120)
    private var previewImage: CGImage?
    private var previewMessage: String?
    private var activePreviewID: UUID?
    private var pinnedSnapshots = CostBoundedCache<UUID, CGImage>(
        maximumCost: 12 * 1024 * 1024,
        costOfValue: { $0.bytesPerRow * $0.height }
    )
    private var pinnedSnapshotMessages: [UUID: String] = [:]
    /// The last frame a live preview showed for each pinned window.
    ///
    /// Stage Manager can move a window into a strip or another stage where the window server hands
    /// out no content for it. The last content seen in this session is shown with a note instead of
    /// nothing. It is bounded like the pin-time stills and dropped with the pin or a mode change.
    private var lastLiveFrames = CostBoundedCache<UUID, CGImage>(
        maximumCost: 12 * 1024 * 1024,
        costOfValue: { $0.bytesPerRow * $0.height }
    )
    /// Last known preview aspect ratio per window, so the panel is sized to that window while its next image loads.
    private var previewAspectRatios: [UUID: Double] = [:]
    var onActivateWindow: ((PinnedWindow) -> Void)?
    var onOpenAccessibilitySettings: (() -> Void)?
    var onPreviewWindow: ((PinnedWindow, @escaping (CGImage?, WindowServiceError?) -> Void) -> Void)?
    var onCapturePinnedSnapshot: ((PinnedWindow, @escaping (CGImage?, WindowServiceError?) -> Void) -> Void)?
    var onStopPreview: (() -> Void)?
    var onOpenScreenRecordingSettings: (() -> Void)?
    var onRetryWindow: ((PinnedWindow) -> Void)?
    var onChooseReattachment: ((PinnedWindow) -> Void)?
    var onRemoveWindow: ((PinnedWindow) -> Void)?
    var onReorderWindows: ((Int, Int) -> Void)?
    var onConfigurationChange: ((DockConfiguration) -> Void)?
    /// Reports a drag monitor status that deserves a notice. The panel shows no text, so the owner
    /// presents it as a toast.
    var onPinningStatusNotice: ((DragMonitorStatus) -> Void)?
    /// Called when the dock panel becomes visible, so pinned content can be refreshed on demand.
    var onPanelRevealed: (() -> Void)?
    /// Called when the dock panel is hidden, so background refreshes can stop.
    var onPanelHidden: (() -> Void)?
    private var previewStartTask: Task<Void, Never>?
    private var previewStopTask: Task<Void, Never>?
    private var previewGeneration: UInt64 = 0
    private var revealState = DockRevealStateMachine()
    private var hideTask: Task<Void, Never>?
    private var hideTaskGeneration: UInt64 = 0
    private var panelMoveTask: Task<Void, Never>?
    private var lastResizeTranslation = CGSize.zero
    private var moveStartFrame: CGRect?
    private var activeResizeHandle: DockResizeHandle?
    private var resizeStartConfiguration: DockConfiguration?
    /// True between the first and last resize event of one gesture, so the configuration is not
    /// re-encoded and persisted on every mouse-dragged frame.
    private var isResizing = false
    private var resizeStartFrame: CGRect?
    private var snapshotCaptureIDs: Set<UUID> = []
    private var snapshotGeneration: UInt64 = 0
    private var isStarted = false
    private var dropInsertionIndex: Int?
    private let dragIconPanel = DragIconPanel()
    var activePreviewWindowID: UUID? { activePreviewID }

    deinit {
        // An explicit close() is still the owner's contract; this is a backstop for the observers and
        // the delayed tasks, which must not outlive the controller.
        screenObserverTokens.forEach(NotificationCenter.default.removeObserver)
        hideTask?.cancel()
        panelMoveTask?.cancel()
        previewStartTask?.cancel()
        previewStopTask?.cancel()
        previewPanelReclaimTask?.cancel()
    }

    func apply(_ configuration: DockConfiguration) {
        let previousMode = self.configuration.previewMode
        self.configuration = configuration
        guard isStarted else { return }
        if previousMode != configuration.previewMode {
            snapshotGeneration &+= 1
            pinnedSnapshots.removeAll()
            pinnedSnapshotMessages.removeAll()
            lastLiveFrames.removeAll()
            snapshotCaptureIDs.removeAll()
        }
        updatePanelContent()
        positionPanel()
        if configuration.previewMode.showsPreview {
            if isPreviewPanelVisible && activeResizeHandle == nil {
                showPreviewPanel()
            }
        } else {
            // Turning previews off closes an open preview and stops the capture session behind it.
            stopPreview()
        }
        let effects = revealState.handle(.autoHideChanged(
            enabled: configuration.autoHide,
            delay: configuration.hideDelay
        ))
        apply(effects)
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        if panel == nil {
            panel = DockPanel(contentRect: .zero)
            panel?.onPointerEntered = { [weak self] in self?.pointerEntered() }
            panel?.onPointerExited = { [weak self] in self?.pointerExited() }
            panel?.onPreviewEntered = { [weak self] window in self?.previewEntered(window) }
            panel?.onPreviewExited = { [weak self] in self?.previewExited() }
            panel?.onPanelMoved = { [weak self] frame in self?.panelMoved(to: frame) }
            panel?.onMovePanel = { [weak self] translation in self?.movePanel(by: translation) }
            panel?.onResizePanel = { [weak self] handle, translation in self?.resizePanel(handle: handle, by: translation) }
        }
        updatePanelContent()
        registerScreenObservers()
        _ = revealState.handle(.start(autoHide: configuration.autoHide))
        positionPanel()
        panel?.orderFrontRegardless()
        if !configuration.autoHide {
            // The panel starts visible, so pinned content is refreshed right away.
            onPanelRevealed?()
        }
    }

    func show() {
        start()
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) {
            targetScreen = screen
            positionPanel()
        }
        cancelHideTask()
        if configuration.autoHide {
            apply(revealState.handle(.revealRequested))
        }
        onPanelRevealed?()
    }

    func hide() {
        cancelHideTask()
        apply(revealState.handle(.stop))
    }

    func pointerEntered() {
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) {
            targetScreen = screen
            positionPanel()
        }
        apply(revealState.handle(.pointerEntered))
    }

    func pointerExited() {
        guard activeResizeHandle == nil else { return }
        // A running drag keeps the panel on screen: the item is carried outside the panel and
        // the panel must not slide away while it is dragged.
        guard !isDraggingItem else { return }
        apply(revealState.handle(.pointerExited(
            autoHide: configuration.autoHide,
            delay: configuration.hideDelay
        )))
    }

    private func previewPointerEntered() {
        cancelPreviewStopTask()
        apply(revealState.handle(.previewEntered))
    }

    private func previewPointerExited() {
        previewExited()
        guard !isDraggingItem else { return }
        apply(revealState.handle(.previewExited(
            autoHide: configuration.autoHide,
            delay: configuration.hideDelay
        )))
    }

    private func apply(_ effects: [DockRevealStateMachine.Effect]) {
        for effect in effects {
            switch effect {
            case .reveal:
                cancelHideTask()
                updateFrame(revealed: true, animate: true)
                panel?.orderFrontRegardless()
                onPanelRevealed?()
            case .hide:
                updateFrame(revealed: false, animate: true)
                panel?.orderFrontRegardless()
                // A drag that is interrupted by the panel hiding must not leave the proxy behind or
                // the item stuck in the dragged state.
                panel?.endDragProxy()
                panel?.resetDrag()
                onPanelHidden?()
            case let .scheduleHide(delay):
                scheduleHide(after: delay)
            case .cancelHide:
                cancelHideTask()
            }
        }
    }

    private func scheduleHide(after delay: Double) {
        cancelHideTask()
        let generation = hideTaskGeneration
        hideTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
            guard
                let self,
                self.isStarted,
                self.hideTaskGeneration == generation
            else { return }
            self.hideTask = nil
            // A running drag keeps the panel on screen. The hide is requested again when the
            // drag ends.
            guard !self.isDraggingItem else { return }
            self.apply(self.revealState.handle(.hideDelayElapsed))
        }
    }

    private func cancelHideTask() {
        hideTaskGeneration &+= 1
        hideTask?.cancel()
        hideTask = nil
    }

    private func updateFrame(revealed: Bool, animate: Bool) {
        // While the user drags the panel, it follows the pointer; automatic reveal/hide must not move it.
        // Resizing is the opposite: each step must update the frame, so only drags are guarded here.
        guard moveStartFrame == nil else { return }
        guard let screen = currentDockScreen(), let panel else { return }
        targetScreen = screen
        let rect = DockPanelGeometry.frame(
            for: configuration,
            in: screen.visibleFrame,
            screenFrame: screen.frame,
            revealed: revealed,
            itemCount: pinnedWindows.count
        )
        let duration = animate ? configuration.animationDuration : 0
        panel.setDockFrame(rect, animationDuration: duration)
    }

    private func positionPanel() {
        updateFrame(revealed: revealState.isRevealed, animate: false)
    }

    /// System-driven moves are restored from the persisted edge position after the display layout settles.
    private func panelMoved(to frame: CGRect) {
        panelMoveTask?.cancel()
        panelMoveTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(350))
            } catch {
                return
            }
            guard let self, self.moveStartFrame == nil else { return }
            if let screen = self.panel?.screen ?? NSScreen.screens.first(where: { $0.frame.intersects(frame) }) {
                self.targetScreen = screen
            }
            self.positionPanel()
        }
    }

    /// Snaps the panel to the nearest edge from where it is released, animating from that frame. The configuration
    /// changes together with the animation target, so the panel never jumps back to its previous edge first.
    private func snapPanel(from frame: CGRect) {
        guard isStarted,
              let screen = NSScreen.screens.first(where: { $0.frame.intersects(frame) }) ?? panel?.screen
        else { return }
        targetScreen = screen
        let edge = DockEdgeSnapResolver.edge(for: frame, in: screen.visibleFrame)
        configuration = DockEdgeSnapResolver.configuration(
            from: frame,
            existing: configuration,
            edge: edge,
            visibleFrame: screen.visibleFrame,
            itemCount: pinnedWindows.count
        )
        let snapped = DockPanelGeometry.frame(
            for: configuration,
            in: screen.visibleFrame,
            screenFrame: screen.frame,
            revealed: revealState.isRevealed,
            itemCount: pinnedWindows.count
        )
        panel?.setDockFrame(snapped, animationDuration: configuration.animationDuration)
        onConfigurationChange?(configuration)
        updatePanelContent()
    }

    private func movePanel(by translation: CGSize) {
        guard let panel else { return }
        if translation == .zero {
            let finalFrame = panel.frame
            moveStartFrame = nil
            panelMoveTask?.cancel()
            snapPanel(from: finalFrame)
            return
        }
        if moveStartFrame == nil {
            beginMovingPanel()
        }
        guard let moveStartFrame else { return }
        // The panel's content is unchanged while moving, so avoid requesting a redraw on every drag event.
        panel.setDockFrame(
            moveStartFrame.offsetBy(dx: translation.width, dy: -translation.height),
            display: false
        )
    }

    private func beginMovingPanel() {
        guard moveStartFrame == nil, let panel else { return }
        moveStartFrame = panel.frame
        panelMoveTask?.cancel()
        panelMoveTask = nil
    }

    private func resizePanel(handle: DockResizeHandle, by translation: CGSize) {
        if handle == .none {
            let didResize = isResizing
            lastResizeTranslation = .zero
            activeResizeHandle = nil
            resizeStartConfiguration = nil
            resizeStartFrame = nil
            isResizing = false
            if let panel, panel.frame.contains(NSEvent.mouseLocation) {
                _ = revealState.handle(.pointerEntered)
            } else {
                apply(revealState.handle(.pointerExited(
                    autoHide: configuration.autoHide,
                    delay: configuration.hideDelay
                )))
            }
            updatePanelContent()
            // Persist once when the gesture ends instead of writing UserDefaults on every frame.
            if didResize {
                onConfigurationChange?(configuration)
            }
            return
        }
        isResizing = true
        if activeResizeHandle != handle || resizeStartConfiguration == nil {
            cancelHideTask()
            apply(revealState.handle(.pointerEntered))
            activeResizeHandle = handle
            lastResizeTranslation = .zero
            resizeStartConfiguration = configuration
            if let screen = currentDockScreen() {
                resizeStartFrame = DockPanelGeometry.frame(for: configuration, in: screen.visibleFrame, itemCount: pinnedWindows.count)
            }
        }
        lastResizeTranslation.width += translation.width
        lastResizeTranslation.height += translation.height
        let delta = lastResizeTranslation
        guard let screen = currentDockScreen() else { return }
        var updated = resizeStartConfiguration ?? configuration
        let previousFrame = resizeStartFrame ?? DockPanelGeometry.frame(for: configuration, in: screen.visibleFrame, itemCount: pinnedWindows.count)
        let resizeMode = DockResizeResolver.mode(for: handle, edge: updated.edge)
        switch updated.edge {
        case .left:
            if resizeMode != .thickness {
                let isTop = handle == .top || handle == .topRight || handle == .topLeft
                updated.dockLength += isTop ? -delta.height : delta.height
            }
            if resizeMode != .length { updated.thickness += delta.width }
        case .right:
            if resizeMode != .thickness {
                let isTop = handle == .top || handle == .topLeft || handle == .topRight
                updated.dockLength += isTop ? -delta.height : delta.height
            }
            if resizeMode != .length { updated.thickness -= delta.width }
        case .bottom:
            if resizeMode != .thickness {
                let isLeft = handle == .left || handle == .topLeft || handle == .bottomLeft
                updated.dockLength += isLeft ? -delta.width : delta.width
            }
            if resizeMode != .length { updated.thickness -= delta.height }
        }
        updated = updated.validated()
        configuration = updated
        // Re-render every resize step so icons scale live with the panel.
        updatePanelContent()
        switch updated.edge {
        case .left, .right:
            let origin = DockResizeResolver.origin(
                for: handle,
                edge: updated.edge,
                previousFrame: previousFrame,
                newLength: updated.dockLength
            )
            configuration.edgePosition = DockEdgeSnapResolver.normalizedPosition(
                for: CGRect(x: previousFrame.minX, y: origin, width: updated.thickness, height: updated.dockLength),
                edge: updated.edge,
                in: screen.visibleFrame
            )
        case .bottom:
            let origin = DockResizeResolver.origin(
                for: handle,
                edge: updated.edge,
                previousFrame: previousFrame,
                newLength: updated.dockLength
            )
            configuration.edgePosition = DockEdgeSnapResolver.normalizedPosition(
                for: CGRect(x: origin, y: previousFrame.minY, width: updated.dockLength, height: updated.thickness),
                edge: updated.edge,
                in: screen.visibleFrame
            )
        }
        configuration = configuration.validated()
        // No persistence here: a resize emits this on every dragged frame. The final geometry is
        // persisted once when the gesture ends (handle == .none).
        positionPanel()
    }

    private func registerScreenObservers() {
        guard screenObserverTokens.isEmpty else { return }
        let center = NotificationCenter.default
        screenObserverTokens = [
            NSApplication.didChangeScreenParametersNotification,
            NSWindow.didChangeScreenNotification
        ].map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.screenConfigurationChanged() }
            }
        }
    }

    private func screenConfigurationChanged() {
        panelMoveTask?.cancel()
        panelMoveTask = nil
        if let targetScreen,
           !NSScreen.screens.contains(where: { Self.displayID(for: $0) == Self.displayID(for: targetScreen) }) {
            self.targetScreen = nil
        }
        if let panelScreen = panel?.screen,
           !NSScreen.screens.contains(where: { Self.displayID(for: $0) == Self.displayID(for: panelScreen) }) {
            targetScreen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        }
        positionPanel()
        if isPreviewPanelVisible {
            showPreviewPanel()
        }
    }

    private func screenForPointer() -> NSScreen? {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) } ?? currentDockScreen()
    }

    private func currentDockScreen() -> NSScreen? {
        if let targetScreen,
           let currentScreen = NSScreen.screens.first(where: { Self.displayID(for: $0) == Self.displayID(for: targetScreen) }) {
            return currentScreen
        }
        if let panelScreen = panel?.screen,
           NSScreen.screens.contains(where: { Self.displayID(for: $0) == Self.displayID(for: panelScreen) }) {
            return panelScreen
        }
        return NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    }

    func updateTargetDisplay(atCoreGraphicsPoint point: CGPoint) {
        let displays = NSScreen.screens.compactMap(displayGeometry(for:))
        guard let display = DisplayGeometryResolver.display(atCoreGraphicsPoint: point, among: displays),
              let screen = NSScreen.screens.first(where: { Self.displayID(for: $0) == display.identifier })
        else { return }
        if let targetScreen,
           Self.displayID(for: targetScreen) == Self.displayID(for: screen) {
            return
        }
        targetScreen = screen
        guard let panel else { return }
        let rect = DockPanelGeometry.frame(
            for: configuration,
            in: screen.visibleFrame,
            screenFrame: screen.frame,
            revealed: revealState.isRevealed,
            itemCount: pinnedWindows.count
        )
        panel.setDockFrame(rect)
        panel.orderFrontRegardless()
    }

    private func screenForCoreGraphicsPoint(_ point: CGPoint) -> NSScreen? {
        let displays = NSScreen.screens.compactMap(displayGeometry(for:))
        guard let display = DisplayGeometryResolver.display(atCoreGraphicsPoint: point, among: displays) else {
            return nil
        }
        return NSScreen.screens.first { Self.displayID(for: $0) == display.identifier }
    }

    private static func displayID(for screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            .map { CGDirectDisplayID($0.uint32Value) }
    }

    private func displayGeometry(for screen: NSScreen) -> DisplayGeometry? {
        guard let displayID = Self.displayID(for: screen) else { return nil }
        return DisplayGeometry(
            identifier: displayID,
            frame: screen.frame,
            visibleFrame: screen.visibleFrame,
            coreGraphicsBounds: CGDisplayBounds(displayID)
        )
    }

    func close() {
        isStarted = false
        cancelHideTask()
        panelMoveTask?.cancel()
        panelMoveTask = nil
        stopPreview()
        // stopPreview() schedules a reclaim task; cancel it after so no idle task outlives close().
        previewPanelReclaimTask?.cancel()
        previewPanelReclaimTask = nil
        snapshotGeneration &+= 1
        pinnedSnapshots.removeAll()
        pinnedSnapshotMessages.removeAll()
        lastLiveFrames.removeAll()
        snapshotCaptureIDs.removeAll()
        screenObserverTokens.forEach(NotificationCenter.default.removeObserver)
        screenObserverTokens.removeAll()
        _ = revealState.handle(.stop)
        dragIconPanel.hide()
        panel?.close()
        panel = nil
    }

    func updatePinnedWindows(_ windows: [PinnedWindow]) {
        let itemCountChanged = windows.count != pinnedWindows.count
        pinnedWindows = windows
        let activeIDs = Set(windows.map(\.id))
        pinnedSnapshots.retainAll(keys: activeIDs)
        lastLiveFrames.retainAll(keys: activeIDs)
        pinnedSnapshotMessages = pinnedSnapshotMessages.filter { activeIDs.contains($0.key) }
        previewAspectRatios = previewAspectRatios.filter { activeIDs.contains($0.key) }
        snapshotCaptureIDs.formIntersection(activeIDs)
        if let activePreviewID, !windows.contains(where: { $0.id == activePreviewID }) {
            stopPreview()
        }
        if activeResizeHandle == nil {
            updatePanelContent()
            if itemCountChanged {
                updateFrame(revealed: revealState.isRevealed, animate: true)
            }
        }
    }

    func captureSnapshotForPinnedWindow(_ window: PinnedWindow) {
        guard isStarted else { return }
        guard configuration.previewMode == .pinnedSnapshot else { return }
        guard #available(macOS 14.0, *) else {
            pinnedSnapshotMessages[window.id] = DockStrings.text(.snapshotRequiresMacOS14, language: configuration.language)
            if activePreviewID == window.id {
                previewMessage = pinnedSnapshotMessages[window.id]
                showPreviewPanel()
            }
            return
        }
        guard pinnedSnapshots.value(for: window.id) == nil,
              snapshotCaptureIDs.insert(window.id).inserted
        else { return }
        guard let onCapturePinnedSnapshot else {
            snapshotCaptureIDs.remove(window.id)
            return
        }
        let generation = snapshotGeneration
        onCapturePinnedSnapshot(window) { [weak self] image, error in
            guard let self else { return }
            self.snapshotCaptureIDs.remove(window.id)
            guard self.isStarted,
                  generation == self.snapshotGeneration,
                  self.configuration.previewMode == .pinnedSnapshot,
                  self.pinnedWindows.contains(where: { $0.id == window.id })
            else { return }
            guard let image else {
                self.pinnedSnapshotMessages.removeValue(forKey: window.id)
                if self.activePreviewID == window.id {
                    self.previewMessage = Self.previewMessage(
                        for: nil,
                        error: error,
                        language: self.configuration.language
                    )
                    self.showPreviewPanel()
                }
                return
            }
            self.pinnedSnapshots.insert(image, for: window.id)
            self.previewAspectRatios[window.id] = Self.aspectRatio(of: image)
            self.pinnedSnapshotMessages.removeValue(forKey: window.id)
            if self.activePreviewID == window.id {
                self.previewImage = image
                self.previewMessage = nil
                self.showPreviewPanel()
            }
        }
    }

    /// Reports a change of the drag monitor status. The panel shows no text, so the notice is
    /// presented as a toast by the owner.
    func setPinningStatus(_ status: DragMonitorStatus) {
        pinningStatus = status
        switch status {
        case .inputMonitoringRequired, .accessibilityDenied, .eventTapUnavailable, .eventTapDisabled,
             .windowNotPinned, .windowNoLongerAvailable, .windowAlreadyPinned:
            onPinningStatusNotice?(status)
            switch status {
            case .windowNotPinned, .windowNoLongerAvailable, .windowAlreadyPinned:
                show()
            default:
                break
            }
        default:
            break
        }
    }

    private func updatePanelContent() {
        panel?.apply(
            configuration,
            pinnedWindows: pinnedWindows,
            dropInsertionIndex: dropInsertionIndex,
            onActivateWindow: { [weak self] window in self?.onActivateWindow?(window) },
            onOpenAccessibilitySettings: { [weak self] in self?.onOpenAccessibilitySettings?() },
            onPreviewEntered: { [weak self] window in self?.previewEntered(window) },
            onPreviewExited: { [weak self] in self?.previewExited() },
            onRetryWindow: { [weak self] window in
                switch window.availability {
                case .needsReattachment, .ownerTerminated:
                    // The window of the application is gone, so the entry is bound to a current
                    // window of that application again.
                    self?.onChooseReattachment?(window)
                case .available, .windowUnavailable:
                    self?.onRetryWindow?(window)
                }
            },
            onRemoveWindow: { [weak self] window in self?.onRemoveWindow?(window) },
            onReorderWindows: { [weak self] from, to in self?.onReorderWindows?(from, to) },
            onMovePanel: { [weak self] translation in self?.movePanel(by: translation) ?? () },
            onMoveDragStarted: { [weak self] in self?.beginMovingPanel() },
            onResizePanel: { [weak self] handle, translation in self?.resizePanel(handle: handle, by: translation) ?? () },
            onDragStateChanged: { [weak self] dragging in
                guard let self else { return }
                self.isDraggingItem = dragging
                // An open preview would sit under the pointer while the item is dragged.
                if dragging { self.stopPreview() }
                // The preview panel must not take the pointer events of a running drag.
                self.previewPanel?.ignoresMouseEvents = dragging
                guard !dragging else { return }
                // The panel stayed on screen during the drag. The pointer is usually outside it
                // now, so the panel may hide again.
                if let panel = self.panel, !panel.frame.contains(NSEvent.mouseLocation) {
                    self.pointerExited()
                }
            }
        )
    }

    func previewEntered(_ window: PinnedWindow) {
        guard window.availability == .available else { return }
        // With previews turned off, hovering a pinned item shows nothing; clicking still activates it.
        guard configuration.previewMode.showsPreview else { return }
        // While an item is dragged, the pointer crosses the preview panel and the preview would
        // open and close again and again, capturing an image on every round.
        guard !isDraggingItem else { return }
        cancelPreviewStopTask()
        guard activePreviewID != window.id else { return }
        cancelPreviewStartTask()
        previewGeneration &+= 1
        let generation = previewGeneration
        activePreviewID = window.id
        previewStartTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(250))
            } catch {
                return
            }
            guard let self, self.previewGeneration == generation else { return }
            self.previewStartTask = nil
            self.previewImage = nil
            self.previewMessage = DockStrings.text(.loadingPreview, language: self.configuration.language)
            self.showPreviewPanel()
            let deliver: (CGImage?, WindowServiceError?) -> Void = { [weak self] image, error in
                guard let self, self.previewGeneration == generation else { return }
                if let image {
                    self.previewAspectRatios[window.id] = Self.aspectRatio(of: image)
                    if self.configuration.previewMode == .live {
                        self.lastLiveFrames.insert(image, for: window.id)
                    }
                    self.previewImage = image
                    self.previewMessage = Self.previewMessage(for: image, error: error, language: self.configuration.language)
                } else {
                    // The live preview has no image. A window that is not on screen falls back to the
                    // last content this session showed for it; everything else keeps its message.
                    let fallback = Self.livePreviewFallback(
                        lastFrame: self.lastLiveFrames.value(for: window.id),
                        error: error,
                        language: self.configuration.language
                    )
                    if let fallbackImage = fallback.image {
                        self.previewAspectRatios[window.id] = Self.aspectRatio(of: fallbackImage)
                    }
                    self.previewImage = fallback.image
                    self.previewMessage = fallback.message
                }
                self.showPreviewPanel()
            }
            if self.configuration.previewMode == .pinnedSnapshot {
                if let snapshot = self.pinnedSnapshots.value(for: window.id) {
                    deliver(snapshot, nil)
                } else if let message = self.pinnedSnapshotMessages[window.id] {
                    self.previewMessage = message
                    self.showPreviewPanel()
                    if message == DragMonitorStatus.previewUnavailable.message {
                        self.pinnedSnapshotMessages.removeValue(forKey: window.id)
                        self.captureSnapshotForPinnedWindow(window)
                    }
                } else {
                    self.previewMessage = DockStrings.text(.capturingPreview, language: self.configuration.language)
                    self.showPreviewPanel()
                    self.captureSnapshotForPinnedWindow(window)
                }
            } else if self.configuration.previewMode == .live {
                self.onPreviewWindow?(window, deliver)
            }
        }
    }

    /// The image and message to show when a live preview delivered no image.
    ///
    /// A window that is not on screen — an inactive tab, or a window Stage Manager moved into a strip
    /// or another stage, for which the window server keeps no content — shows the last frame this
    /// session captured for it, annotated like a still of its last content. Any other failure is
    /// reported unchanged, so a stale image never hides a real problem.
    static func livePreviewFallback(
        lastFrame: CGImage?,
        error: WindowServiceError?,
        language: DockLanguage
    ) -> (image: CGImage?, message: String?) {
        if error == .windowNotVisible, let lastFrame {
            return (lastFrame, DockStrings.text(.windowNotVisibleStill, language: language))
        }
        return (nil, previewMessage(for: nil, error: error, language: language))
    }

    /// The message shown in the preview panel. A window that exists but is not on screen gets its own
    /// wording, because it is a different situation from a window that is gone.
    ///
    /// A still of such a window is its last content rather than a live view, so it keeps a message
    /// next to the image instead of being presented as a live frame.
    static func previewMessage(
        for image: CGImage?,
        error: WindowServiceError?,
        language: DockLanguage
    ) -> String? {
        if image != nil {
            return error == .windowNotVisible
                ? DockStrings.text(.windowNotVisibleStill, language: language)
                : nil
        }
        if error == .windowNotVisible {
            return DockStrings.text(.windowNotVisible, language: language)
        }
        return DragMonitorStatus.previewUnavailable.message
    }

    func previewExited() {
        cancelPreviewStopTask()
        if previewStartTask != nil {
            // The preview of the item the pointer just left never started, and the preview that is still
            // on screen belongs to another item. Close it and stop its capture session, so no stream
            // outlives the item it shows.
            stopPreview()
            return
        }
        let generation = previewGeneration
        previewStopTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(180))
            } catch {
                return
            }
            guard let self, self.previewGeneration == generation else { return }
            self.stopPreview()
        }
    }

    private func cancelPreviewStartTask() {
        previewStartTask?.cancel()
        previewStartTask = nil
    }

    private func cancelPreviewStopTask() {
        previewStopTask?.cancel()
        previewStopTask = nil
    }

    private func stopPreview() {
        // The panel instance is kept and only hidden: recreating the panel and its SwiftUI tree
        // for every hover churns the view and layer caches.
        let wasPreviewActive = activePreviewID != nil || isPreviewPanelVisible
        previewGeneration &+= 1
        activePreviewID = nil
        cancelPreviewStartTask()
        cancelPreviewStopTask()
        onStopPreview?()
        previewImage = nil
        previewMessage = nil
        isPreviewPanelVisible = false
        previewPanel?.orderOut(nil)
        // The captured frame is released with the preview; the panel itself is reclaimed later.
        previewPanel?.releaseContent()
        schedulePreviewPanelReclaim()
        if wasPreviewActive && isStarted {
            apply(revealState.handle(.previewExited(
                autoHide: configuration.autoHide,
                delay: configuration.hideDelay
            )))
        }
    }

    /// Reclaims the preview panel after it has been unused for a while.
    ///
    /// The panel holds a hosting view, a SwiftUI tree and a material backing store. Keeping it for
    /// the rest of the session is wasteful once the user stops previewing, so it is released after
    /// an idle period and recreated on demand.
    private func schedulePreviewPanelReclaim() {
        previewPanelReclaimTask?.cancel()
        previewPanelReclaimTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: Self.previewPanelIdleTimeout)
            } catch {
                return
            }
            guard let self, !self.isPreviewPanelVisible, self.activePreviewID == nil else { return }
            self.previewPanel?.releaseContent()
            self.previewPanel = nil
            self.previewPanelReclaimTask = nil
        }
    }

    func stopActivePreview() {
        stopPreview()
    }

    private static func aspectRatio(of image: CGImage) -> Double {
        Double(image.width) / Double(max(image.height, 1))
    }

    private func showPreviewPanel() {
        guard let screen = currentDockScreen() else { return }
        let activeWindow = pinnedWindows.first { $0.id == activePreviewID }
        let appName = activeWindow?.processIdentifier
            .flatMap { NSRunningApplication(processIdentifier: pid_t($0))?.localizedName }
            ?? activeWindow?.displayLabel
        if previewPanel == nil {
            previewPanel = WindowPreviewPanel()
            previewPanel?.onPointerEntered = { [weak self] in
                self?.previewPointerEntered()
            }
            previewPanel?.onPointerExited = { [weak self] in
                self?.previewPointerExited()
            }
        }
        previewPanelReclaimTask?.cancel()
        previewPanelReclaimTask = nil
        let previewMessageText = previewMessage == DragMonitorStatus.previewUnavailable.message
            ? DockStrings.text(.previewUnavailableStatus, language: configuration.language)
            : previewMessage
        previewPanel?.update(
            image: previewImage,
            message: previewMessageText,
            showsSettingsButton: previewMessage == DragMonitorStatus.previewUnavailable.message,
            imageAspectRatio: previewImage.map(Self.aspectRatio(of:))
                ?? activePreviewID.flatMap { previewAspectRatios[$0] }
                ?? 16.0 / 9.0,
            previewPanelWidth: configuration.previewPanelWidth,
            previewPanelHeight: configuration.automaticallySizesPreviewHeight ? nil : configuration.previewPanelHeight,
            appName: appName,
            windowTitle: activeWindow?.title,
            showsWindowTitle: true,
            language: configuration.language,
            dockFrame: panel?.frame ?? .zero,
            anchorFrame: activePreviewID.flatMap { panel?.itemScreenFrame(for: $0) },
            visibleFrame: screen.visibleFrame,
            edge: configuration.edge,
            onPointerEntered: { [weak self] in self?.previewPointerEntered() },
            onPointerExited: { [weak self] in self?.previewPointerExited() },
            onActivateWindow: { [weak self] in
                guard let self,
                      let activePreviewID = self.activePreviewID,
                      let window = self.pinnedWindows.first(where: { $0.id == activePreviewID })
                else { return }
                self.onActivateWindow?(window)
            },
            onOpenScreenRecordingSettings: { [weak self] in self?.onOpenScreenRecordingSettings?() }
        )
        isPreviewPanelVisible = true
    }

    var windowDiscoveryBounds: CGRect {
        guard let panel, let screen = panel.screen ?? screenForPointer(),
              let geometry = displayGeometry(for: screen) else { return .zero }
        let frame = panel.frame
        return geometry.coreGraphicsRect(fromAppKit: frame)
    }

    func pinnedWindowInsertionIndex(atCoreGraphicsPoint point: CGPoint) -> Int? {
        guard let panel,
              let screen = panel.screen ?? screenForPointer(),
              let geometry = displayGeometry(for: screen) else { return nil }
        return panel.insertionIndex(atScreenPoint: geometry.appKitPoint(fromCoreGraphics: point))
    }

    func updateDropInsertion(atCoreGraphicsPoint point: CGPoint, candidate: WindowCandidate?) {
        let isOverPanel = windowDiscoveryBounds.contains(point)
        let index = isOverPanel ? pinnedWindowInsertionIndex(atCoreGraphicsPoint: point) : nil
        setDropInsertionIndex(index)
        if isOverPanel, let candidate {
            dragIconPanel.show(processIdentifier: candidate.processIdentifier, at: NSEvent.mouseLocation)
        } else {
            dragIconPanel.hide()
        }
    }

    func clearDropInsertion() {
        dragIconPanel.hide()
        setDropInsertionIndex(nil)
    }

    private func setDropInsertionIndex(_ index: Int?) {
        guard index != dropInsertionIndex else { return }
        let wasDragging = dropInsertionIndex != nil
        dropInsertionIndex = index
        updatePanelContent()
        if index != nil, !wasDragging {
            apply(revealState.handle(.pointerEntered))
        } else if index == nil, wasDragging, !(panel?.frame.contains(NSEvent.mouseLocation) ?? false) {
            apply(revealState.handle(.pointerExited(autoHide: configuration.autoHide, delay: configuration.hideDelay)))
        }
    }
}
