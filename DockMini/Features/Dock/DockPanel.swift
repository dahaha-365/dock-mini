import AppKit
import SwiftUI

final class DockPanel: NSPanel {
    private let hostingView: DockPanelHostingView
    private var isApplyingProgrammaticFrame = false
    private var programmaticFrameGeneration: UInt64 = 0
    private var lastProgrammaticFrame: NSRect?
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

    init(contentRect: NSRect) {
        hostingView = DockPanelHostingView(rootView: DockPanelContent(
            configuration: DockConfiguration(),
            onPointerEntered: {},
            onPointerExited: {},
            pinnedWindows: [],
            onActivateWindow: { _ in },
            activationErrorMessage: nil,
            activationRequiresAccessibility: false,
            pinningMessage: nil,
            onOpenAccessibilitySettings: {},
            onPreviewEntered: { _ in },
            onPreviewExited: {},
            onRetryWindow: { _ in },
            onRemoveWindow: { _ in },
            onReorderWindows: { _, _ in },
            onMovePanel: { _ in },
            onMoveDragStarted: {},
            onResizePanel: { _, _ in }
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
        hostingView.rootView = DockPanelContent(
            configuration: configuration,
            onPointerEntered: { [weak self] in self?.onPointerEntered?() },
            onPointerExited: { [weak self] in self?.onPointerExited?() },
            pinnedWindows: pinnedWindows,
            onActivateWindow: onActivateWindow,
            activationErrorMessage: activationErrorMessage,
            activationRequiresAccessibility: activationRequiresAccessibility,
            pinningMessage: pinningMessage,
            onOpenAccessibilitySettings: onOpenAccessibilitySettings,
            onPreviewEntered: { [weak self] window in self?.onPreviewEntered?(window) },
            onPreviewExited: onPreviewExited,
            onRetryWindow: onRetryWindow,
            onRemoveWindow: onRemoveWindow,
            onReorderWindows: onReorderWindows,
            onMovePanel: onMovePanel,
            onMoveDragStarted: onMoveDragStarted,
            onResizePanel: onResizePanel
        )
    }

    func updateConfiguration(_ configuration: DockConfiguration) {
        hostingView.updatePanelConfiguration(configuration)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func setDockFrame(_ frame: NSRect, animationDuration: TimeInterval = 0) {
        programmaticFrameGeneration &+= 1
        let generation = programmaticFrameGeneration
        lastProgrammaticFrame = frame
        isApplyingProgrammaticFrame = true
        guard animationDuration > 0 else {
            setFrame(frame, display: true)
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
            animator().setFrame(frame, display: true)
        }
    }
}

private final class DockPanelHostingView: NSHostingView<DockPanelContent> {
    var panelConfiguration = DockConfiguration()
    var onResizePanel: ((DockResizeHandle, CGSize) -> Void)?
    private let resizeView = DockPanelResizeView(frame: .zero)

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard resizeView.superview == nil else { return }
        addSubview(resizeView)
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

    private func updateResizeViewConfiguration() {
        resizeView.edge = panelConfiguration.edge
        resizeView.revealStrip = panelConfiguration.revealStrip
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
    let onActivateWindow: (PinnedWindow) -> Void
    let activationErrorMessage: String?
    let activationRequiresAccessibility: Bool
    let pinningMessage: String?
    let onOpenAccessibilitySettings: () -> Void
    let onPreviewEntered: (PinnedWindow) -> Void
    let onPreviewExited: () -> Void
    let onRetryWindow: (PinnedWindow) -> Void
    let onRemoveWindow: (PinnedWindow) -> Void
    let onReorderWindows: (Int, Int) -> Void
    let onMovePanel: (CGSize) -> Void
    let onMoveDragStarted: () -> Void
    let onResizePanel: (DockResizeHandle, CGSize) -> Void

    private func t(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: configuration.language)
    }

    var body: some View {
        Group {
            if configuration.edge == .bottom {
                HStack(spacing: configuration.itemSpacing) { content }
            } else {
                VStack(spacing: configuration.itemSpacing) { content }
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .center
        )
        .padding(10)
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
        .transaction { transaction in transaction.animation = nil }
        .onHover { isInside in
            if isInside {
                onPointerEntered()
            } else {
                onPreviewExited()
                onPointerExited()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if pinnedWindows.isEmpty {
            Image(systemName: "macwindow")
                .font(.system(size: configuration.iconSize, weight: .medium))
                .foregroundStyle(.secondary)
            Text(t(.dockMini))
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else {
            ForEach(Array(pinnedWindows.enumerated()), id: \.element.id) { index, window in
                Button {
                    onActivateWindow(window)
                } label: {
                    VStack(spacing: 3) {
                        let adaptiveIconSize = min(configuration.iconSize, max(configuration.thickness - 20, 20))
                        ZStack {
                            appIcon(for: window)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: adaptiveIconSize, height: adaptiveIconSize)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: adaptiveIconSize)
                        Text(window.title ?? window.displayLabel)
                            .lineLimit(1)
                            .font(.caption2)
                            .frame(height: 14)
                            .opacity(configuration.showsWindowTitles ? 1 : 0)
                    }
                    .frame(
                        width: configuration.edge == .bottom ? 84 : max(configuration.thickness - 20, 28),
                        height: min(configuration.iconSize, max(configuration.thickness - 20, 20)) + 18
                    )
                }
                .buttonStyle(.plain)
                .disabled(window.availability != .available)
                .help("\(t(.activateWindow)): \(window.title ?? window.displayLabel)")
                .contextMenu {
                    Button(t(.removeFromDock)) { onRemoveWindow(window) }
                }
                .onHover { isInside in
                    if isInside {
                        onPreviewEntered(window)
                    } else {
                        onPreviewExited()
                    }
                }
                .draggable(window.id.uuidString)
                .dropDestination(for: String.self) { identifiers, _ in
                    guard let identifier = identifiers.first,
                          let sourceIndex = pinnedWindows.firstIndex(where: { $0.id.uuidString == identifier })
                    else { return false }
                    onReorderWindows(sourceIndex, index)
                    return true
                }
                if window.availability == .windowUnavailable {
                    Button(t(.tryAgain)) { onRetryWindow(window) }
                        .font(.caption2)
                        .buttonStyle(.borderless)
                }
                if window.availability == .ownerTerminated {
                    Text(t(.appClosed))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button(t(.remove)) { onRemoveWindow(window) }
                        .font(.caption2)
                        .buttonStyle(.borderless)
                }
                if window.availability == .needsReattachment {
                    Button(t(.chooseWindow)) { onRetryWindow(window) }
                        .font(.caption2)
                        .buttonStyle(.borderless)
                    Button(t(.remove)) { onRemoveWindow(window) }
                        .font(.caption2)
                        .buttonStyle(.borderless)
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

}

private final class DockPanelResizeView: NSView {
    var edge: DockEdge = .left
    var revealStrip: Double = 4
    var onResize: ((DockResizeHandle, CGSize) -> Void)?
    private var activeHandle: DockResizeHandle?
    private var tracking: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(
            rect: .zero,
            options: [.cursorUpdate, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        )
        if let tracking { addTrackingArea(tracking) }
        super.updateTrackingAreas()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        for region in DockResizeCursorResolver.cursorRegions(size: bounds.size, edge: edge, revealStrip: revealStrip) {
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

    override func mouseMoved(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        guard let handle = handle(at: convert(event.locationInWindow, from: nil)) else { return }
        activeHandle = handle
        setResizeCursor(for: handle)
        onResize?(handle, .zero)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let activeHandle else { return }
        onResize?(activeHandle, CGSize(width: event.deltaX, height: -event.deltaY))
    }

    override func mouseUp(with event: NSEvent) {
        guard activeHandle != nil else { return }
        activeHandle = nil
        onResize?(.none, .zero)
        NSCursor.arrow.set()
    }

    private func updateCursor(at point: NSPoint) {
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
        return DockResizeCursorResolver.handle(at: topLeftPoint, size: bounds.size, edge: edge, revealStrip: revealStrip)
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
        private var initialLocation: NSPoint?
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

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard isBlankMoveArea(at: convert(point, from: superview)) else { return nil }
            return self
        }

        override func mouseDown(with event: NSEvent) {
            initialLocation = convert(event.locationInWindow, from: nil)
            mouseDownTime = event.timestamp
            isMovingPanel = false
        }

        override func mouseDragged(with event: NSEvent) {
            guard let initialLocation, let mouseDownTime,
                  event.timestamp - mouseDownTime >= 0.25
            else { return }
            if !isMovingPanel {
                isMovingPanel = true
                onMoveDragStarted?()
                NSCursor.closedHand.set()
            }
            let current = convert(event.locationInWindow, from: nil)
            onMovePanel?(CGSize(width: current.x - initialLocation.x, height: current.y - initialLocation.y))
        }

        override func mouseUp(with event: NSEvent) {
            guard isMovingPanel else {
                initialLocation = nil
                mouseDownTime = nil
                return
            }
            initialLocation = nil
            mouseDownTime = nil
            isMovingPanel = false
            NSCursor.arrow.set()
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
                revealStrip: configuration.revealStrip
            ) == nil
        }
    }
}
