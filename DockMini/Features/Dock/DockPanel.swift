import AppKit
import SwiftUI

final class DockPanel: NSPanel {
    private let hostingView: DockPanelHostingView
    /// The model the content observes. The panel updates the content through it, so SwiftUI diffs
    /// the existing view tree instead of rebuilding it on every update.
    private let contentModel: DockPanelContentModel
    private var isApplyingProgrammaticFrame = false
    private var programmaticFrameGeneration: UInt64 = 0
    private var lastProgrammaticFrame: NSRect?
    private(set) var isPanelMoveInProgress = false
    var onPointerEntered: (() -> Void)?
    var onPointerExited: (() -> Void)?
    var onPreviewEntered: ((PinnedWindow) -> Void)?
    var onPreviewExited: (() -> Void)?
    var onRetryWindow: ((PinnedWindow) -> Void)?
    var onRemoveWindow: ((PinnedWindow) -> Void)?
    var onReorderWindows: ((Int, Int) -> Void)?
    var onPanelMoved: ((NSRect) -> Void)?
    var onMovePanel: ((CGSize) -> Void)?
    var onResizePanel: ((DockResizeHandle, CGSize) -> Void)?
    private var pinnedWindowIDs: [UUID] = []
    /// Floating view that carries the dragged item while it is outside the panel.
    private var dragProxy: DockDragProxy?
    /// Watches the drag events while the pointer is outside the panel.
    private var dragEventMonitor: Any?
    /// Gives up a drag that stopped receiving events.
    private var dragWatchdogTask: Task<Void, Never>?
    /// The time of the last drag event.
    private var lastDragEvent = Date.distantPast

    init(contentRect: NSRect) {
        // The content and the panel share one model, so the panel can push updates into the view.
        let model = DockPanelContentModel()
        contentModel = model
        let hosting = DockPanelHostingView(rootView: DockPanelContent(model: model))
        hosting.hitRegions = { [weak model] in model?.hitRegions ?? [] }
        hostingView = hosting
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.layer?.masksToBounds = true
        hostingView.layer?.cornerRadius = DockPanelBackdrop.cornerRadius
        contentView = hostingView
        hostingView.onResizePanel = { [weak self] handle, delta in self?.onResizePanel?(handle, delta) }
        acceptsMouseMovedEvents = true
        delegate = self
    }

    func apply(
        _ configuration: DockConfiguration,
        pinnedWindows: [PinnedWindow],
        dropInsertionIndex: Int?,
        onActivateWindow: @escaping (PinnedWindow) -> Void,
        onOpenAccessibilitySettings: @escaping () -> Void,
        onPreviewEntered: @escaping (PinnedWindow) -> Void,
        onPreviewExited: @escaping () -> Void,
        onRetryWindow: @escaping (PinnedWindow) -> Void,
        onRemoveWindow: @escaping (PinnedWindow) -> Void,
        onReorderWindows: @escaping (Int, Int) -> Void,
        onMovePanel: @escaping (CGSize) -> Void,
        onMoveDragStarted: @escaping () -> Void,
        onResizePanel: @escaping (DockResizeHandle, CGSize) -> Void,
        onDragStateChanged: @escaping (Bool) -> Void
    ) {
        hostingView.updatePanelConfiguration(configuration)
        hostingView.onResizePanel = { [weak self] handle, delta in self?.onResizePanel?(handle, delta) }
        pinnedWindowIDs = pinnedWindows.map(\.id)
        // The content is updated through the model, so SwiftUI diffs the existing view tree
        // instead of rebuilding it on every update.
        let model = contentModel
        model.configuration = configuration
        model.pinnedWindows = pinnedWindows
        model.dropInsertionIndex = dropInsertionIndex
        model.onPointerEntered = { [weak self] in self?.onPointerEntered?() }
        model.onPointerExited = { [weak self] in self?.onPointerExited?() }
        model.onActivateWindow = onActivateWindow
        model.onOpenAccessibilitySettings = onOpenAccessibilitySettings
        model.onPreviewEntered = { [weak self] window in self?.onPreviewEntered?(window) }
        model.onPreviewExited = onPreviewExited
        model.onRetryWindow = onRetryWindow
        model.onRemoveWindow = onRemoveWindow
        model.onDragEnded = { [weak self] window in
            guard let self,
                  DockItemDragResolver.shouldRemove(
                    at: NSEvent.mouseLocation,
                    panelFrame: self.frame
                  )
            else { return }
            onRemoveWindow(window)
        }
        model.onReorderWindows = onReorderWindows
        model.onMovePanel = onMovePanel
        model.onMoveDragStarted = onMoveDragStarted
        model.onResizePanel = onResizePanel
        model.panelLocation = { [weak self] screenPoint in
            guard let self, let contentView = self.contentView else { return .zero }
            let windowPoint = self.convertPoint(fromScreen: screenPoint)
            return contentView.convert(windowPoint, from: nil)
        }
        model.onDragBegan = { [weak self] window in
            self?.beginDragProxy(for: window)
            onDragStateChanged(true)
        }
        model.onDragChanged = { [weak self] in self?.updateDragProxy() }
        model.onDragFinished = { [weak self] in
            self?.endDragProxy()
            onDragStateChanged(false)
        }
    }

    /// Shows the dragged item under the pointer, also outside the panel bounds.
    ///
    /// The panel clips its content to its own frame, so an item that is dragged past the panel edge
    /// would disappear. The proxy is a separate floating view that follows the pointer.
    func beginDragProxy(for window: PinnedWindow) {
        if dragProxy == nil {
            dragProxy = DockDragProxy()
        }
        dragProxy?.present(
            icon: AppIconCache.icon(forBundleIdentifier: window.bundleIdentifier),
            title: window.title ?? window.displayLabel,
            configuration: hostingView.panelConfiguration,
            screen: NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        )
        contentModel.draggedWindowID = window.id
        startDragEventMonitor()
        startDragWatchdog()
    }

    /// Watches the drag events.
    ///
    /// The drag gesture of the panel only sees the events inside the panel window, so the drag
    /// would stop at the panel edge. The proxy covers the screen while the item is dragged, so the
    /// events stay with this app, and a local monitor sees all of them.
    private func startDragEventMonitor() {
        stopDragEventMonitor()
        dragEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return event }
            switch event.type {
            case .leftMouseDragged:
                self.updateDragProxy()
            case .leftMouseUp:
                self.contentModel.dragReleaseCount &+= 1
            default:
                break
            }
            return event
        }
    }

    private func stopDragEventMonitor() {
        if let dragEventMonitor {
            NSEvent.removeMonitor(dragEventMonitor)
            self.dragEventMonitor = nil
        }
    }

    /// Keeps the dragged item under the pointer and tracks where it would be dropped.
    func updateDragProxy() {
        lastDragEvent = Date()
        dragProxy?.followPointer()
        updateReorderTarget()
    }

    /// Tracks where the dragged item would land.
    ///
    /// The list itself is only reordered when the drag ends: reordering during the drag would move
    /// the items under the pointer, which would change the target again and start a reorder loop.
    /// The insertion position is shown between the items while the drag runs.
    private func updateReorderTarget() {
        guard let draggedWindowID = contentModel.draggedWindowID else { return }
        // Outside the panel the item is about to be removed, so no place is made for it.
        guard frame.contains(NSEvent.mouseLocation) else {
            contentModel.dragInsertionIndex = nil
            return
        }
        // The dragged item keeps no slot, so the position is counted between the remaining items.
        let layoutIDs = contentModel.pinnedWindows
            .filter { $0.id != draggedWindowID }
            .map(\.id)
        let frames = layoutIDs.compactMap { contentModel.frames[$0] }
        let isBottomEdge = hostingView.panelConfiguration.edge == .bottom
        let centers = frames.map { isBottomEdge ? $0.midX : $0.midY }
        let location = contentModel.panelLocation(NSEvent.mouseLocation)
        let coordinate = isBottomEdge ? location.x : location.y
        contentModel.dragInsertionIndex = PinnedWindowOrder.insertionIndex(
            centers: centers,
            coordinate: coordinate
        )
    }

    /// Gives up a drag that stopped receiving events.
    ///
    /// While the pointer is outside the panel, the events arrive at the proxy. If the pointer is
    /// held still, no event arrives at all, so the state of the mouse button tells whether the
    /// gesture is still running.
    private func startDragWatchdog() {
        dragWatchdogTask?.cancel()
        dragWatchdogTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled else { return }
                guard self.contentModel.draggedWindowID != nil else { return }
                // The pointer may be held still: no event arrives, but the button is still down.
                guard Date().timeIntervalSince(self.lastDragEvent) > 2 else { continue }
                guard NSEvent.pressedMouseButtons & 1 == 0 else { continue }
                self.contentModel.dragReleaseCount &+= 1
                return
            }
        }
    }

    /// Hides the proxy that carries the dragged item.
    func endDragProxy() {
        dragWatchdogTask?.cancel()
        dragWatchdogTask = nil
        dragProxy?.dismiss()
        stopDragEventMonitor()
        contentModel.draggedWindowID = nil
        contentModel.dragInsertionIndex = nil
    }

    /// Gives up a running drag, for example when the panel hides.
    func resetDrag() {
        contentModel.dragResetID &+= 1
    }

    func updateConfiguration(_ configuration: DockConfiguration) {
        hostingView.updatePanelConfiguration(configuration)
    }

    func setPanelMoveInProgress(_ isMoving: Bool) {
        isPanelMoveInProgress = isMoving
        if isMoving {
            NSCursor.closedHand.set()
        } else {
            hostingView.updateCursorAtMouseLocation()
        }
    }

    func itemScreenFrame(for id: UUID) -> CGRect? {
        guard let frame = contentModel.frames[id] else { return nil }
        let hitFrame = DockItemLayout.hitFrame(forItemFrame: frame, configuration: hostingView.panelConfiguration)
        return convertToScreen(hostingView.convert(hitFrame, to: nil))
    }

    func insertionIndex(atScreenPoint point: NSPoint) -> Int? {
        let windowPoint = convertPoint(fromScreen: point)
        let localPoint = hostingView.convert(windowPoint, from: nil)
        guard !pinnedWindowIDs.isEmpty else { return 0 }
        let frames = pinnedWindowIDs.compactMap { contentModel.frames[$0] }
        guard frames.count == pinnedWindowIDs.count else { return nil }
        let isBottomEdge = hostingView.panelConfiguration.edge == .bottom
        let centers = frames.map { isBottomEdge ? $0.midX : $0.midY }
        let coordinate = isBottomEdge ? localPoint.x : localPoint.y
        return PinnedWindowOrder.insertionIndex(centers: centers, coordinate: coordinate)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func setDockFrame(_ frame: NSRect, animationDuration: TimeInterval = 0, display: Bool = true) {
        programmaticFrameGeneration &+= 1
        let generation = programmaticFrameGeneration
        lastProgrammaticFrame = frame
        isApplyingProgrammaticFrame = true
        guard animationDuration > 0 else {
            setFrame(frame, display: display)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.programmaticFrameGeneration == generation else { return }
                self.isApplyingProgrammaticFrame = false
            }
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animationDuration
            context.completionHandler = { [weak self] in
                guard let self, self.programmaticFrameGeneration == generation else { return }
                self.isApplyingProgrammaticFrame = false
            }
            animator().setFrame(frame, display: display)
        }
    }
}

private final class DockPanelHostingView: NSHostingView<DockPanelContent> {
    var panelConfiguration = DockConfiguration()
    var onResizePanel: ((DockResizeHandle, CGSize) -> Void)?
    /// The pinned item hit regions in this view's coordinates, reported by the SwiftUI content.
    var hitRegions: () -> [CGRect] = { [] }
    private let resizeView = DockPanelResizeView(frame: .zero)

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard resizeView.superview == nil else { return }
        addSubview(resizeView)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let pointInHostingView = superview.map { convert(point, from: $0) } ?? point
        // Keep the resize band's size unchanged and route it first. On thin panels it may overlap an icon's
        // pointer region; the resize view must receive the event to update the cursor and begin resizing.
        if resizeView.hitTest(pointInHostingView) != nil {
            return resizeView
        }
        if self.hitRegions().contains(where: { $0.contains(pointInHostingView) }) {
            return super.hitTest(point)
        }
        if let moveView = findMoveView(in: self),
           moveView.isMoveHit(at: pointInHostingView, in: self) {
            return moveView
        }
        return super.hitTest(point)
    }

    private func findMoveView(in view: NSView) -> DockPanelMoveView.MoveView? {
        if let moveView = view as? DockPanelMoveView.MoveView {
            return moveView
        }
        for subview in view.subviews {
            if let moveView = findMoveView(in: subview) {
                return moveView
            }
        }
        return nil
    }

    override func layout() {
        super.layout()
        resizeView.frame = bounds
        updateResizeViewConfiguration()
        resizeView.onResize = { [weak self] handle, delta in self?.onResizePanel?(handle, delta) }
        resizeView.window?.invalidateCursorRects(for: resizeView)
    }

    func updatePanelConfiguration(_ configuration: DockConfiguration) {
        panelConfiguration = configuration
        updateResizeViewConfiguration()
    }

    func updateCursorAtMouseLocation() {
        resizeView.updateCursorAtMouseLocation()
    }

    private func updateResizeViewConfiguration() {
        resizeView.edge = panelConfiguration.edge
        resizeView.inset = DockItemLayout.resizeInset(for: panelConfiguration)
        resizeView.window?.invalidateCursorRects(for: resizeView)
    }
}

extension DockPanel: NSWindowDelegate {
    func windowDidMove(_ notification: Notification) {
        guard !isApplyingProgrammaticFrame else { return }
        if let lastProgrammaticFrame, frame.equalTo(lastProgrammaticFrame) {
            self.lastProgrammaticFrame = nil
            return
        }
        lastProgrammaticFrame = nil
        onPanelMoved?(frame)
    }
}

/// Observable state of the dock panel content.
///
/// The panel updates its content through this model, so SwiftUI diffs the existing view tree
/// instead of rebuilding it on every update. The model also carries the drag events that arrive
/// while the pointer is outside the panel.
final class DockPanelContentModel: ObservableObject {
    @Published var configuration = DockConfiguration()
    @Published var pinnedWindows: [PinnedWindow] = []
    @Published var dropInsertionIndex: Int?
    /// Incremented when the pointer is released.
    @Published var dragReleaseCount = 0
    /// Incremented when a running drag has to be given up, for example when the panel hides.
    @Published var dragResetID = 0

    var onPointerEntered: () -> Void = {}
    var onPointerExited: () -> Void = {}
    var onActivateWindow: (PinnedWindow) -> Void = { _ in }
    var onOpenAccessibilitySettings: () -> Void = {}
    var onPreviewEntered: (PinnedWindow) -> Void = { _ in }
    var onPreviewExited: () -> Void = {}
    var onRetryWindow: (PinnedWindow) -> Void = { _ in }
    var onRemoveWindow: (PinnedWindow) -> Void = { _ in }
    var onDragEnded: (PinnedWindow) -> Void = { _ in }
    var onReorderWindows: (Int, Int) -> Void = { _, _ in }
    var onMovePanel: (CGSize) -> Void = { _ in }
    var onMoveDragStarted: () -> Void = {}
    var onResizePanel: (DockResizeHandle, CGSize) -> Void = { _, _ in }
    /// The frames of the laid-out items.
    ///
    /// They are kept here and not in the view state: writing them back would re-render the panel
    /// on every frame of a layout animation, and the animation would never settle.
    var frames: [UUID: CGRect] = [:]
    /// Pointer-hit regions of the items. The hovered item claims its whole cell so its hover actions stay clickable;
    /// the others claim only a tight square around the icon, leaving the rest of the panel draggable.
    var hitRegions: [CGRect] = []
    /// Converts a screen point into the coordinate space of the panel content.
    var panelLocation: (CGPoint) -> CGPoint = { $0 }
    var onDragBegan: (PinnedWindow) -> Void = { _ in }
    var onDragChanged: () -> Void = {}
    var onDragFinished: () -> Void = {}
    /// The item that is being dragged.
    var draggedWindowID: UUID?
    /// The position an item that is dragged inside the panel would be inserted at.
    ///
    /// The index counts the items that stay in the layout, so it is the boundary between two
    /// items and not the index of the item under the pointer.
    @Published var dragInsertionIndex: Int?
}

private struct DockPanelContent: View {
    @ObservedObject var model: DockPanelContentModel
    // The body reads its state through the model, so the panel can update the content in place.
    private var configuration: DockConfiguration { model.configuration }
    private var pinnedWindows: [PinnedWindow] { model.pinnedWindows }
    private var dropInsertionIndex: Int? { model.dropInsertionIndex }
    private var onPointerEntered: () -> Void { model.onPointerEntered }
    private var onPointerExited: () -> Void { model.onPointerExited }
    private var onActivateWindow: (PinnedWindow) -> Void { model.onActivateWindow }
    private var onOpenAccessibilitySettings: () -> Void { model.onOpenAccessibilitySettings }
    private var onPreviewEntered: (PinnedWindow) -> Void { model.onPreviewEntered }
    private var onPreviewExited: () -> Void { model.onPreviewExited }
    private var onRetryWindow: (PinnedWindow) -> Void { model.onRetryWindow }
    private var onRemoveWindow: (PinnedWindow) -> Void { model.onRemoveWindow }
    private var onDragEnded: (PinnedWindow) -> Void { model.onDragEnded }
    private var onReorderWindows: (Int, Int) -> Void { model.onReorderWindows }
    private var onMovePanel: (CGSize) -> Void { model.onMovePanel }
    private var onMoveDragStarted: () -> Void { model.onMoveDragStarted }
    private var onResizePanel: (DockResizeHandle, CGSize) -> Void { model.onResizePanel }
    @State private var draggedWindowID: UUID?
    /// True once the pointer moved during a drag, so a click is not mistaken for a drag.
    @State private var didDragMove = false
    /// Hover feedback is applied after the pointer settles, so sweeping across the panel does not
    /// rebuild the item list for every item the pointer passes.
    @StateObject private var hoverSettle = DockHoverSettle()
    private var hoveredWindowID: UUID? { hoverSettle.hoveredWindowID }

    private func t(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: configuration.language)
    }

    var body: some View {
        GeometryReader { proxy in
            let isBottomEdge = configuration.edge == .bottom
            // Scrolling uses the full panel width; the padding is only along the length axis so badges
            // at the item edges are never clipped by the scroll viewport. Scrollbars are hidden to keep thin panels usable.
            ScrollView(isBottomEdge ? Axis.Set.horizontal : Axis.Set.vertical, showsIndicators: false) {
                Group {
                    if isBottomEdge {
                        HStack(spacing: configuration.itemSpacing) { content }
                    } else {
                        VStack(spacing: configuration.itemSpacing) { content }
                    }
                }
                .padding(isBottomEdge ? .horizontal : .vertical, DockItemLayout.edgePadding)
                .padding(.bottom, DockItemLayout.trailingTitleBand(for: configuration))
                // The place for the dragged item opens and closes with a short slide.
                .animation(.easeOut(duration: 0.12), value: model.dragInsertionIndex)
                // Both minimums are needed: a ScrollView places smaller content at its top-leading corner on the cross axis.
                .frame(
                    minWidth: proxy.size.width,
                    minHeight: proxy.size.height,
                    alignment: .center
                )
                .animation(.easeInOut(duration: configuration.animationDuration), value: pinnedWindows.map(\.id))
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .center
        )
        .contentShape(RoundedRectangle(cornerRadius: DockPanelBackdrop.cornerRadius, style: .continuous))
        .background {
            ZStack {
                if #available(macOS 26.0, *) {
                    // The glass renders the surface and its rounded edge itself.
                    Color.clear
                        .glassEffect(
                            .regular,
                            in: RoundedRectangle(cornerRadius: DockPanelBackdrop.cornerRadius, style: .continuous)
                        )
                } else {
                    RoundedRectangle(cornerRadius: DockPanelBackdrop.cornerRadius, style: .continuous)
                        .fill(.regularMaterial)
                }
                DockPanelMoveView(
                    configuration: configuration,
                    onMovePanel: onMovePanel,
                    onMoveDragStarted: onMoveDragStarted
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DockPanelBackdrop.cornerRadius, style: .continuous))
        .onPreferenceChange(DockItemFramePreferenceKey.self) {
            model.frames = $0
            reportHitRegions()
        }
        .onChange(of: hoveredWindowID) { _ in reportHitRegions() }
        .onChange(of: model.dragResetID) { _ in cancelDrag() }
        .onChange(of: model.dragReleaseCount) { _ in releaseDrag() }
        .onHover { isInside in
            if isInside {
                onPointerEntered()
            } else {
                onPreviewExited()
                onPointerExited()
            }
        }
        .coordinateSpace(name: "dockPanel")
        .overlay(alignment: .topLeading) {
            if let indicator = insertionIndicator,
               let rect = DockInsertionIndicatorGeometry.rect(
                   forInsertionAt: indicator.index,
                   itemFrames: indicator.frames,
                   edge: configuration.edge,
                   spacing: configuration.itemSpacing
               ) {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
                    .animation(.easeOut(duration: 0.12), value: indicator.index)
                    .allowsHitTesting(false)
            }
        }
    }

    private func reportHitRegions() {
        let itemFrames = model.frames
        var regions: [CGRect] = []
        regions.reserveCapacity(pinnedWindows.count)
        for window in pinnedWindows {
            guard let frame = itemFrames[window.id] else { continue }
            if window.id == hoveredWindowID {
                regions.append(frame)
            } else {
                regions.append(
                    DockItemLayout.hitFrame(forItemFrame: frame, configuration: configuration)
                )
            }
        }
        model.hitRegions = regions
    }

    @ViewBuilder
    private var content: some View {
        if pinnedWindows.isEmpty {
            // Brand placeholder: muted while idle so it does not compete with the panel, full strength when a
            // window is dragged over the panel and can be dropped here.
            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: DockItemLayout.iconSide(for: configuration), height: DockItemLayout.iconSide(for: configuration))
                .saturation(dropInsertionIndex == nil ? 0.4 : 1)
                .opacity(dropInsertionIndex == nil ? 0.55 : 1)
            Text(t(.dockMini))
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else {
            ForEach(Array(layoutWindows.enumerated()), id: \.element.id) { index, window in
                // The place for the dragged item is an empty slot between two items: the
                // neighbours are pushed apart while it is dragged.
                if index == model.dragInsertionIndex {
                    insertionGap
                }
                let adaptiveIconSize = DockItemLayout.iconSide(for: configuration)
                Button {
                    // Not using .disabled: it would also disable the hover actions overlaid on this item.
                    guard window.availability == .available,
                          draggedWindowID != window.id
                    else { return }
                    onActivateWindow(window)
                } label: {
                    appIcon(for: window)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: adaptiveIconSize, height: adaptiveIconSize)
                        .opacity(window.availability == .available ? 1 : 0.45)
                        .frame(width: itemSize.width, height: itemSize.height)
                        .highPriorityGesture(itemDragGesture(for: window))
                }
                .buttonStyle(.plain)
                .overlay {
                    if hoveredWindowID == window.id {
                        itemActionOverlay(for: window, iconSide: adaptiveIconSize)
                    }
                }
                .overlay(alignment: .top) {
                    if configuration.showsWindowTitles {
                        TitleCapsule(
                            text: window.title ?? window.displayLabel,
                            maximumWidth: DockItemLayout.titleMaximumWidth(for: configuration),
                            verticalPadding: 0,
                            scrolls: hoveredWindowID == window.id
                        )
                        .padding(.top, DockItemLayout.badgeInset + adaptiveIconSize)
                        .allowsHitTesting(false)
                    }
                }
                .contextMenu {
                    Button(t(.removeFromDock)) { onRemoveWindow(window) }
                }
                .onHover { isInside in
                    if isInside {
                        hoverSettle.pointerEntered(window.id)
                        onPreviewEntered(window)
                    } else {
                        hoverSettle.pointerExited(window.id)
                        onPreviewExited()
                    }
                }
                .background {
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: DockItemFramePreferenceKey.self,
                            value: [window.id: geometry.frame(in: .named("dockPanel"))]
                        )
                    }
                }
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
    }

    /// The items as they are laid out. The dragged item keeps no slot, so the remaining items close
    /// the gap immediately while it is carried by the proxy.
    private var layoutWindows: [PinnedWindow] {
        guard let draggedWindowID else { return pinnedWindows }
        return pinnedWindows.filter { $0.id != draggedWindowID }
    }

    /// The insertion position that is shown while a window is dropped on the panel.
    private var insertionIndicator: (index: Int, frames: [CGRect])? {
        guard model.dragInsertionIndex == nil else { return nil }
        if let index = model.dropInsertionIndex {
            return (index, pinnedWindows.compactMap { model.frames[$0.id] })
        }
        return nil
    }

    /// The empty slot that holds the dragged item while it is dragged over the panel.
    ///
    /// The slot is as long as an item, so the two neighbours are pushed apart and the place for
    /// the dragged item is visible.
    private var insertionGap: some View {
        let size = DockItemLayout.size(for: configuration)
        return Color.clear.frame(
            width: configuration.edge == .bottom ? size.width : 0,
            height: configuration.edge == .bottom ? 0 : size.height
        )
    }

    private func appIcon(for window: PinnedWindow) -> Image {
        // Reuse the bounded icon cache: resolving the URL and decoding the icon on every render
        // re-decodes the bitmap each time, which is expensive while resizing or refreshing the list.
        if let icon = AppIconCache.icon(forBundleIdentifier: window.bundleIdentifier) {
            return Image(nsImage: icon)
        }
        return Image(systemName: window.availability == .available ? "app" : "exclamationmark.triangle")
    }

    private var itemSize: CGSize {
        DockItemLayout.size(for: configuration)
    }

    /// State actions floating over the icon on hover, so they take no layout space.
    @ViewBuilder
    private func itemActionOverlay(for window: PinnedWindow, iconSide: CGFloat) -> some View {
        switch window.availability {
        case .available:
            EmptyView()
        case .needsReattachment:
            iconActionButton(systemName: "rectangle.stack", help: t(.chooseWindow), iconSide: iconSide, for: window) {
                onRetryWindow(window)
            }
        case .windowUnavailable:
            iconActionButton(systemName: "arrow.clockwise", help: t(.tryAgain), iconSide: iconSide, for: window) {
                onRetryWindow(window)
            }
        case .ownerTerminated:
            // The application is gone, so the window is restored the same way as a window that
            // needs a new binding: the chooser offers the windows of the application again.
            iconActionButton(systemName: "rectangle.stack", help: t(.chooseWindow), iconSide: iconSide, for: window) {
                onRetryWindow(window)
            }
        }
    }

    /// Circular system-symbol action centered on the icon. Text is kept out of the control so it fits every language.
    ///
    /// The button carries the drag of the item, so an item that needs a new window can be dragged
    /// from its action as well.
    private func iconActionButton(systemName: String, help: String, iconSide: CGFloat, for window: PinnedWindow, action: @escaping () -> Void) -> some View {
        let diameter: CGFloat = 22
        let centerY = DockItemLayout.badgeInset + iconSide / 2
        return ZStack(alignment: .top) {
            Color.clear.allowsHitTesting(false)
            Button {
                // A drag that moved the pointer must not trigger the action.
                guard !didDragMove else { return }
                action()
            } label: {
                Image(systemName: systemName)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: diameter, height: diameter)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(.separator, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .highPriorityGesture(itemDragGesture(for: window))
            .help(help)
            .accessibilityLabel(help)
            .offset(y: centerY - diameter / 2)
        }
    }

    /// The drag of an item. The icon and the hover actions of the item share it, so an item that
    /// needs a new window can be dragged as well.
    private func itemDragGesture(for window: PinnedWindow) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("dockPanel"))
            .onChanged { _ in
                didDragMove = true
                if draggedWindowID != window.id {
                    // The other items close the gap the dragged item leaves.
                    withAnimation(.easeOut(duration: 0.12)) {
                        draggedWindowID = window.id
                    }
                    model.onDragBegan(window)
                }
                model.onDragChanged()
            }
            .onEnded { _ in
                finishDrag(for: window)
            }
    }

    /// Moves the dragged item to the position it was dropped on.
    ///
    /// The index counts the items that stay in the layout, which is the position the indicator
    /// showed while the item was dragged.
    private func applyPendingReorder() {
        guard let draggedWindowID, let destinationIndex = model.dragInsertionIndex else { return }
        guard let sourceIndex = pinnedWindows.firstIndex(where: { $0.id == draggedWindowID }),
              sourceIndex != destinationIndex
        else { return }
        onReorderWindows(sourceIndex, destinationIndex)
    }

    /// Handles the release of the pointer.
    private func releaseDrag() {
        guard let draggedWindowID,
              let window = pinnedWindows.first(where: { $0.id == draggedWindowID })
        else { return }
        finishDrag(for: window)
    }

    /// Ends the drag: the item is removed when it was released outside the panel, and the new
    /// position is applied.
    private func finishDrag(for window: PinnedWindow) {
        guard draggedWindowID == window.id else { return }
        // The items slide to their new place instead of jumping.
        withAnimation(.easeOut(duration: 0.12)) {
            onDragEnded(window)
            applyPendingReorder()
            endDrag()
        }
    }

    /// Gives up a drag that is no longer running.
    private func cancelDrag() {
        guard draggedWindowID != nil else { return }
        endDrag()
    }

    /// Puts the item back and clears the drag state.
    private func endDrag() {
        withAnimation(.easeOut(duration: 0.12)) {
            draggedWindowID = nil
        }
        didDragMove = false
        model.onDragFinished()
    }
}

private struct DockItemFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]

    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private final class DockPanelResizeView: NSView {
    var edge: DockEdge = .left
    var inset: CGFloat = 1
    var onResize: ((DockResizeHandle, CGSize) -> Void)?
    private var activeHandle: DockResizeHandle?
    private var lastResizeMouseLocation: NSPoint?
    private var tracking: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(
            rect: bounds,
            options: [.cursorUpdate, .mouseMoved, .mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        if let tracking { addTrackingArea(tracking) }
        super.updateTrackingAreas()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        for region in DockResizeCursorResolver.cursorRegions(size: bounds.size, edge: edge, inset: inset) {
            addCursorRect(
                region.rect,
                cursor: DockResizeCursorResolver.nativeCursor(
                    for: DockResizeCursorResolver.style(for: region.handle, edge: edge)
                )
            )
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard handle(at: convert(point, from: superview)) != nil else { return nil }
        return self
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    // Non-activating panels do not always receive cursorUpdate, so the cursor is also set on enter and reset on exit.
    override func mouseEntered(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        guard activeHandle == nil else { return }
        if (window as? DockPanel)?.isPanelMoveInProgress == true {
            NSCursor.closedHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    func updateCursorAtMouseLocation() {
        guard let window else {
            NSCursor.arrow.set()
            return
        }
        let pointInWindow = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        updateCursor(at: convert(pointInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        guard let handle = handle(at: convert(event.locationInWindow, from: nil)) else { return }
        activeHandle = handle
        lastResizeMouseLocation = NSEvent.mouseLocation
        setResizeCursor(for: handle)
        onResize?(handle, .zero)
        guard let window else {
            finishResize()
            return
        }
        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration, mode: .eventTracking) { [weak self] trackedEvent, stop in
            guard let self, let trackedEvent else {
                stop.pointee = true
                return
            }
            switch trackedEvent.type {
            case .leftMouseDragged:
                guard self.activeHandle != nil else {
                    stop.pointee = true
                    return
                }
                self.updateResize(at: NSEvent.mouseLocation)
            case .leftMouseUp:
                self.updateResize(at: NSEvent.mouseLocation)
                self.finishResize()
                stop.pointee = true
            default:
                break
            }
        }
    }

    private func finishResize() {
        guard activeHandle != nil else { return }
        activeHandle = nil
        lastResizeMouseLocation = nil
        onResize?(.none, .zero)
        NSCursor.arrow.set()
    }

    private func updateResize(at mouseLocation: NSPoint) {
        guard let activeHandle, let lastResizeMouseLocation else { return }
        let delta = CGSize(
            width: mouseLocation.x - lastResizeMouseLocation.x,
            height: lastResizeMouseLocation.y - mouseLocation.y
        )
        self.lastResizeMouseLocation = mouseLocation
        guard delta != .zero else { return }
        onResize?(activeHandle, delta)
    }

    private func updateCursor(at point: NSPoint) {
        if (window as? DockPanel)?.isPanelMoveInProgress == true {
            NSCursor.closedHand.set()
            return
        }
        guard activeHandle == nil, let handle = handle(at: point) else {
            NSCursor.arrow.set()
            return
        }
        setResizeCursor(for: handle)
    }

    private func setResizeCursor(for handle: DockResizeHandle) {
        DockResizeCursorResolver.nativeCursor(
            for: DockResizeCursorResolver.style(for: handle, edge: edge)
        ).set()
    }

    private func handle(at point: NSPoint) -> DockResizeHandle? {
        let topLeftPoint = CGPoint(x: point.x, y: isFlipped ? point.y : bounds.height - point.y)
        return DockResizeCursorResolver.handle(at: topLeftPoint, size: bounds.size, edge: edge, inset: inset)
    }
}

private struct DockPanelMoveView: NSViewRepresentable {
    let configuration: DockConfiguration
    let onMovePanel: (CGSize) -> Void
    let onMoveDragStarted: () -> Void

    func makeNSView(context: Context) -> MoveView {
        let view = MoveView(frame: .zero)
        view.update(configuration: configuration, onMovePanel: onMovePanel, onMoveDragStarted: onMoveDragStarted)
        return view
    }

    func updateNSView(_ view: MoveView, context: Context) {
        view.update(configuration: configuration, onMovePanel: onMovePanel, onMoveDragStarted: onMoveDragStarted)
    }

    final class MoveView: NSView {
        private var configuration = DockConfiguration()
        private var onMovePanel: ((CGSize) -> Void)?
        private var onMoveDragStarted: (() -> Void)?
        private var mouseDownTime: TimeInterval?
        private var initialMouseLocation: NSPoint?
        private var isMovingPanel = false

        func update(
            configuration: DockConfiguration,
            onMovePanel: @escaping (CGSize) -> Void,
            onMoveDragStarted: @escaping () -> Void
        ) {
            self.configuration = configuration
            self.onMovePanel = onMovePanel
            self.onMoveDragStarted = onMoveDragStarted
        }

        func isMoveHit(at point: NSPoint, in hostingView: NSView) -> Bool {
            isBlankMoveArea(at: convert(point, from: hostingView))
        }

        /// The hosting view routes blank areas here, so this view never claims hits on its own.
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func mouseDown(with event: NSEvent) {
            initialMouseLocation = NSEvent.mouseLocation
            mouseDownTime = event.timestamp
            isMovingPanel = false
            guard let window else { return }
            window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration, mode: .eventTracking) { [weak self] trackedEvent, stop in
                guard let self, let trackedEvent else {
                    self?.finishMoving()
                    stop.pointee = true
                    return
                }
                switch trackedEvent.type {
                case .leftMouseDragged:
                    self.handleMove(at: NSEvent.mouseLocation, timestamp: trackedEvent.timestamp)
                case .leftMouseUp:
                    self.handleMove(at: NSEvent.mouseLocation, timestamp: trackedEvent.timestamp)
                    self.finishMoving()
                    stop.pointee = true
                default:
                    break
                }
            }
        }

        private func handleMove(at mouseLocation: NSPoint, timestamp: TimeInterval) {
            guard let mouseDownTime,
                  DockPanelMoveThreshold.hasElapsed(since: mouseDownTime, at: timestamp)
            else { return }
            if !isMovingPanel {
                isMovingPanel = true
                // Measure from the pointer position at the moment the panel starts moving. The panel's start frame is
                // captured at the same instant, so the pointer and the panel share one baseline and no distance is lost.
                initialMouseLocation = mouseLocation
                (window as? DockPanel)?.setPanelMoveInProgress(true)
                onMoveDragStarted?()
                return
            }
            guard let initialMouseLocation else { return }
            onMovePanel?(CGSize(
                width: mouseLocation.x - initialMouseLocation.x,
                height: initialMouseLocation.y - mouseLocation.y
            ))
        }

        private func finishMoving() {
            guard isMovingPanel else {
                initialMouseLocation = nil
                mouseDownTime = nil
                return
            }
            initialMouseLocation = nil
            mouseDownTime = nil
            isMovingPanel = false
            (window as? DockPanel)?.setPanelMoveInProgress(false)
            onMovePanel?(.zero)
        }

        private func isBlankMoveArea(at point: NSPoint) -> Bool {
            let width = bounds.width
            let height = bounds.height
            let cornerRadius = DockPanelBackdrop.cornerRadius
            guard bounds.contains(point),
                  point.x >= cornerRadius,
                  point.x <= width - cornerRadius,
                  point.y >= cornerRadius,
                  point.y <= height - cornerRadius,
                  !(point.x < cornerRadius && point.y < cornerRadius),
                  !(point.x > width - cornerRadius && point.y < cornerRadius),
                  !(point.x < cornerRadius && point.y > height - cornerRadius),
                  !(point.x > width - cornerRadius && point.y > height - cornerRadius)
            else { return false }

            return DockResizeCursorResolver.handle(
                at: point,
                size: bounds.size,
                edge: configuration.edge,
                inset: DockItemLayout.resizeInset(for: configuration)
            ) == nil
        }
    }
}
