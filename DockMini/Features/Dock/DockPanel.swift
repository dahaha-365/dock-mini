import AppKit
import SwiftUI

final class DockPanel: NSPanel {
    private let hostingView: DockPanelHostingView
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
    private var itemFrames: [UUID: CGRect] = [:]
    private var pinnedWindowIDs: [UUID] = []

    init(contentRect: NSRect) {
        hostingView = DockPanelHostingView(rootView: DockPanelContent(
            configuration: DockConfiguration(),
            onPointerEntered: {},
            onPointerExited: {},
            pinnedWindows: [],
            dropInsertionIndex: nil,
            onActivateWindow: { _ in },
            activationErrorMessage: nil,
            activationRequiresAccessibility: false,
            pinningMessage: nil,
            onOpenAccessibilitySettings: {},
            onPreviewEntered: { _ in },
            onPreviewExited: {},
            onRetryWindow: { _ in },
            onRemoveWindow: { _ in },
            onDragEnded: { _ in },
            onReorderWindows: { _, _ in },
            onMovePanel: { _ in },
            onMoveDragStarted: {},
            onResizePanel: { _, _ in },
            onItemFramesChange: { _ in },
            onItemHitRegionsChange: { _ in }
        ))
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
        hostingView.layer?.cornerRadius = 16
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
        activationErrorMessage: String?,
        activationRequiresAccessibility: Bool,
        pinningMessage: String?,
        onOpenAccessibilitySettings: @escaping () -> Void,
        onPreviewEntered: @escaping (PinnedWindow) -> Void,
        onPreviewExited: @escaping () -> Void,
        onRetryWindow: @escaping (PinnedWindow) -> Void,
        onRemoveWindow: @escaping (PinnedWindow) -> Void,
        onReorderWindows: @escaping (Int, Int) -> Void,
        onMovePanel: @escaping (CGSize) -> Void,
        onMoveDragStarted: @escaping () -> Void,
        onResizePanel: @escaping (DockResizeHandle, CGSize) -> Void
    ) {
        hostingView.updatePanelConfiguration(configuration)
        hostingView.onResizePanel = { [weak self] handle, delta in self?.onResizePanel?(handle, delta) }
        pinnedWindowIDs = pinnedWindows.map(\.id)
        hostingView.rootView = DockPanelContent(
            configuration: configuration,
            onPointerEntered: { [weak self] in self?.onPointerEntered?() },
            onPointerExited: { [weak self] in self?.onPointerExited?() },
            pinnedWindows: pinnedWindows,
            dropInsertionIndex: dropInsertionIndex,
            onActivateWindow: onActivateWindow,
            activationErrorMessage: activationErrorMessage,
            activationRequiresAccessibility: activationRequiresAccessibility,
            pinningMessage: pinningMessage,
            onOpenAccessibilitySettings: onOpenAccessibilitySettings,
            onPreviewEntered: { [weak self] window in self?.onPreviewEntered?(window) },
            onPreviewExited: onPreviewExited,
            onRetryWindow: onRetryWindow,
            onRemoveWindow: onRemoveWindow,
            onDragEnded: { [weak self] window in
                guard let self,
                      DockItemDragResolver.shouldRemove(
                        at: NSEvent.mouseLocation,
                        panelFrame: self.frame
                      )
                else { return }
                onRemoveWindow(window)
            },
            onReorderWindows: onReorderWindows,
            onMovePanel: onMovePanel,
            onMoveDragStarted: onMoveDragStarted,
            onResizePanel: onResizePanel,
            onItemFramesChange: { [weak self] frames in self?.itemFrames = frames },
            onItemHitRegionsChange: { [weak self] regions in self?.hostingView.itemHitFrames = regions }
        )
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
        guard let frame = itemFrames[id] else { return nil }
        let hitFrame = DockItemLayout.hitFrame(forItemFrame: frame, configuration: hostingView.panelConfiguration)
        return convertToScreen(hostingView.convert(hitFrame, to: nil))
    }

    func insertionIndex(atScreenPoint point: NSPoint) -> Int? {
        let windowPoint = convertPoint(fromScreen: point)
        let localPoint = hostingView.convert(windowPoint, from: nil)
        guard !pinnedWindowIDs.isEmpty else { return 0 }
        let frames = pinnedWindowIDs.compactMap { itemFrames[$0] }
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
    /// Pinned item hit regions in this view's coordinates, reported by the SwiftUI content.
    var itemHitFrames: [CGRect] = []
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
        if itemHitFrames.contains(where: { $0.contains(pointInHostingView) }) {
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

private struct DockPanelContent: View {
    let configuration: DockConfiguration
    let onPointerEntered: () -> Void
    let onPointerExited: () -> Void
    let pinnedWindows: [PinnedWindow]
    let dropInsertionIndex: Int?
    let onActivateWindow: (PinnedWindow) -> Void
    let activationErrorMessage: String?
    let activationRequiresAccessibility: Bool
    let pinningMessage: String?
    let onOpenAccessibilitySettings: () -> Void
    let onPreviewEntered: (PinnedWindow) -> Void
    let onPreviewExited: () -> Void
    let onRetryWindow: (PinnedWindow) -> Void
    let onRemoveWindow: (PinnedWindow) -> Void
    let onDragEnded: (PinnedWindow) -> Void
    let onReorderWindows: (Int, Int) -> Void
    let onMovePanel: (CGSize) -> Void
    let onMoveDragStarted: () -> Void
    let onResizePanel: (DockResizeHandle, CGSize) -> Void
    let onItemFramesChange: ([UUID: CGRect]) -> Void
    /// Pointer-hit regions of the items. The hovered item claims its whole cell so its hover actions stay clickable;
    /// the others claim only a tight square around the icon, leaving the rest of the panel draggable.
    let onItemHitRegionsChange: ([CGRect]) -> Void
    @State private var draggedWindowID: UUID?
    @State private var dragStartIndex: Int?
    @State private var dragTranslation = CGSize.zero
    @State private var lastReorderTargetID: UUID?
    @State private var itemFrames: [UUID: CGRect] = [:]
    @State private var hoveredWindowID: UUID?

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
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.regularMaterial)
                DockPanelMoveView(
                    configuration: configuration,
                    onMovePanel: onMovePanel,
                    onMoveDragStarted: onMoveDragStarted
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onPreferenceChange(DockItemFramePreferenceKey.self) {
            itemFrames = $0
            onItemFramesChange($0)
            reportHitRegions()
        }
        .onChange(of: hoveredWindowID) { _ in reportHitRegions() }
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
            if let dropInsertionIndex,
               let rect = DockInsertionIndicatorGeometry.rect(
                   forInsertionAt: dropInsertionIndex,
                   itemFrames: pinnedWindows.compactMap { itemFrames[$0.id] },
                   edge: configuration.edge,
                   spacing: configuration.itemSpacing
               ) {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
                    .animation(.easeOut(duration: 0.12), value: dropInsertionIndex)
                    .allowsHitTesting(false)
            }
        }
    }

    private func reportHitRegions() {
        let regions = pinnedWindows.compactMap { window -> CGRect? in
            guard let frame = itemFrames[window.id] else { return nil }
            return window.id == hoveredWindowID
                ? frame
                : DockItemLayout.hitFrame(forItemFrame: frame, configuration: configuration)
        }
        onItemHitRegionsChange(regions)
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
            ForEach(Array(pinnedWindows.enumerated()), id: \.element.id) { index, window in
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
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 8, coordinateSpace: .named("dockPanel"))
                                .onChanged { value in
                                    dragTranslation = value.translation
                                    reorderDraggedWindow(window.id, at: value.location)
                                }
                                .onEnded { _ in
                                    onDragEnded(window)
                                    withAnimation(.easeOut(duration: 0.12)) {
                                        draggedWindowID = nil
                                        dragStartIndex = nil
                                        dragTranslation = .zero
                                    }
                                    lastReorderTargetID = nil
                                }
                        )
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
                        hoveredWindowID = window.id
                        onPreviewEntered(window)
                    } else {
                        if hoveredWindowID == window.id {
                            hoveredWindowID = nil
                        }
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
                .offset(dragOffset(for: window.id))
                .zIndex(draggedWindowID == window.id ? 1 : 0)
                .transaction { transaction in
                    if draggedWindowID == window.id {
                        transaction.animation = nil
                    }
                }
            }
        }
        if let activationErrorMessage {
            Text(activationErrorMessage)
                .font(.caption2)
                .foregroundStyle(.secondary)
            if activationRequiresAccessibility {
                Button(t(.accessibilitySettings), action: onOpenAccessibilitySettings)
                    .font(.caption2)
                    .buttonStyle(.borderless)
            }
        }
        if let pinningMessage {
            Text(pinningMessage)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func appIcon(for window: PinnedWindow) -> Image {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: window.bundleIdentifier) else {
            return Image(systemName: window.availability == .available ? "app" : "exclamationmark.triangle")
        }
        return Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
    }

    private var itemSize: CGSize {
        DockItemLayout.size(for: configuration)
    }

    private var itemStride: CGFloat {
        DockItemLayout.stride(for: configuration)
    }

    /// State actions floating over the icon on hover, so they take no layout space.
    @ViewBuilder
    private func itemActionOverlay(for window: PinnedWindow, iconSide: CGFloat) -> some View {
        let pillTop = DockItemLayout.badgeInset + iconSide / 2 - 9
        switch window.availability {
        case .available:
            EmptyView()
        case .needsReattachment:
            iconActionButton(systemName: "rectangle.stack", help: t(.chooseWindow), iconSide: iconSide) {
                onRetryWindow(window)
            }
        case .windowUnavailable:
            iconActionButton(systemName: "arrow.clockwise", help: t(.tryAgain), iconSide: iconSide) {
                onRetryWindow(window)
            }
        case .ownerTerminated:
            ZStack(alignment: .top) {
                Color.clear.allowsHitTesting(false)
                Text(t(.appClosed))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, pillTop)
                    .allowsHitTesting(false)
            }
        }
    }

    /// Circular system-symbol action centered on the icon. Text is kept out of the control so it fits every language.
    private func iconActionButton(systemName: String, help: String, iconSide: CGFloat, action: @escaping () -> Void) -> some View {
        let diameter: CGFloat = 22
        let centerY = DockItemLayout.badgeInset + iconSide / 2
        return ZStack(alignment: .top) {
            Color.clear.allowsHitTesting(false)
            Button(action: action) {
                Image(systemName: systemName)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: diameter, height: diameter)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(.separator, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .help(help)
            .accessibilityLabel(help)
            .offset(y: centerY - diameter / 2)
        }
    }

    /// Keeps the dragged item under the pointer while its layout slot moves with reordering.
    private func dragOffset(for windowID: UUID) -> CGSize {
        guard draggedWindowID == windowID,
              let dragStartIndex,
              let currentIndex = pinnedWindows.firstIndex(where: { $0.id == windowID })
        else { return .zero }
        let slotDisplacement = CGFloat(currentIndex - dragStartIndex) * itemStride
        return CGSize(
            width: dragTranslation.width - (configuration.edge == .bottom ? slotDisplacement : 0),
            height: dragTranslation.height - (configuration.edge == .bottom ? 0 : slotDisplacement)
        )
    }

    private func reorderDraggedWindow(_ windowID: UUID, at location: CGPoint) {
        if draggedWindowID == nil {
            draggedWindowID = windowID
            dragStartIndex = pinnedWindows.firstIndex(where: { $0.id == windowID })
        }
        guard draggedWindowID == windowID else { return }
        guard let targetWindowID = itemFrames.first(where: { $0.value.contains(location) })?.key else {
            lastReorderTargetID = nil
            return
        }
        guard lastReorderTargetID != targetWindowID else { return }
        lastReorderTargetID = targetWindowID
        guard let sourceIndex = pinnedWindows.firstIndex(where: { $0.id == windowID }),
              let destinationIndex = pinnedWindows.firstIndex(where: { $0.id == targetWindowID }),
              sourceIndex != destinationIndex
        else { return }
        onReorderWindows(sourceIndex, destinationIndex)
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
            let cornerRadius: CGFloat = 16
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
