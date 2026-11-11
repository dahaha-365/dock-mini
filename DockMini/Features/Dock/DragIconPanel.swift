import AppKit

@MainActor
final class DragIconPanel {
    private static let size: CGFloat = 56

    private let panel: NSPanel
    private let imageView = NSImageView()
    private var processIdentifier: pid_t?

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.size, height: Self.size),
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
        imageView.imageScaling = .scaleProportionallyUpOrDown
        panel.contentView = imageView
    }

    func show(processIdentifier: pid_t, at point: NSPoint) {
        if self.processIdentifier != processIdentifier {
            self.processIdentifier = processIdentifier
            imageView.image = NSRunningApplication(processIdentifier: processIdentifier)?.icon
        }
        panel.setFrameOrigin(NSPoint(x: point.x - Self.size / 2, y: point.y - Self.size / 2))
        panel.orderFrontRegardless()
    }

    func hide() {
        processIdentifier = nil
        panel.orderOut(nil)
    }
}
