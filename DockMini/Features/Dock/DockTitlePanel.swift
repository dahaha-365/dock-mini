import AppKit
import SwiftUI

@MainActor
final class DockTitlePanel {
    private let panel: NSPanel
    private let hostingView = NSHostingView(rootView: TitleCapsule(text: "", maximumWidth: 0))

    init() {
        panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.contentView = hostingView
    }

    func show(
        title: String,
        maximumWidth: CGFloat,
        anchor: CGRect,
        dockFrame: CGRect,
        edge: DockEdge,
        visibleFrame: CGRect
    ) {
        hostingView.rootView = TitleCapsule(text: title, maximumWidth: maximumWidth)
        let size = hostingView.fittingSize
        let origin = DockTitlePlacement.origin(
            size: size,
            anchor: anchor,
            dockFrame: dockFrame,
            edge: edge,
            visibleFrame: visibleFrame
        )
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}
