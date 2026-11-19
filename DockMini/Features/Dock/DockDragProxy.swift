import AppKit
import SwiftUI

/// Carries the dragged dock item and keeps the drag alive while the pointer is outside the panel.
///
/// The panel clips its content to its own frame, so an item that is dragged past the panel edge
/// would simply disappear. This floating view follows the pointer instead, so the dragged item
/// stays visible for the whole gesture, inside the panel and outside it. It shows the same icon and
/// the same window title as the panel item.
///
/// While the item is dragged, the proxy covers the screen and receives the pointer events itself:
/// the drag gesture of the panel only sees the events inside the panel window, so the drag would
/// stop at the panel edge. A tracking session would deliver them too, but it runs a modal loop and
/// freezes the app while the pointer is held.
@MainActor
final class DockDragProxy: NSPanel {
    /// The proxy receives the events itself: the hosting view must not take the hits.
    private final class PassThroughHostingView<Content: View>: NSHostingView<Content> {
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }

    /// The carried item. It is a separate view inside the proxy, so following the pointer is a
    /// plain view move instead of a new SwiftUI tree on every mouse event.
    private let itemView: PassThroughHostingView<DockDragProxyContent>
    private let containerView = NSView(frame: .zero)

    init() {
        itemView = PassThroughHostingView(rootView: DockDragProxyContent(
            icon: nil,
            title: "",
            configuration: DockConfiguration()
        ))
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = false
        isReleasedWhenClosed = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        contentView = containerView
        containerView.addSubview(itemView)
    }

    /// Shows the icon and the title of the dragged item under the pointer.
    func present(icon: NSImage?, title: String, configuration: DockConfiguration, screen: NSScreen?) {
        itemView.rootView = DockDragProxyContent(
            icon: icon,
            title: title,
            configuration: configuration
        )
        // The proxy covers the whole screen while the item is dragged, so every pointer event of the
        // gesture reaches it, wherever the pointer is.
        let frame = screen?.frame ?? NSScreen.main?.frame ?? .zero
        setFrame(frame, display: true)
        containerView.frame = NSRect(origin: .zero, size: frame.size)
        layoutItem(at: NSEvent.mouseLocation)
        orderFrontRegardless()
    }

    /// Keeps the item under the pointer.
    ///
    /// The proxy follows the pointer onto another screen, so the gesture keeps reaching it.
    func followPointer() {
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }),
           frame != screen.frame {
            setFrame(screen.frame, display: true)
            containerView.frame = NSRect(origin: .zero, size: screen.frame.size)
        }
        layoutItem(at: pointer)
    }

    func dismiss() {
        orderOut(nil)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Places the carried item so that its icon sits under the pointer.
    private func layoutItem(at pointer: NSPoint) {
        let size = itemView.fittingSize
        guard size.width > 0, size.height > 0 else { return }
        itemView.setFrameSize(size)
        let point = convertPoint(fromScreen: pointer)
        itemView.setFrameOrigin(NSPoint(
            x: point.x - size.width / 2,
            y: point.y - size.height / 2
        ))
    }
}

/// The icon of the dragged item with its window title, laid out like the panel item.
private struct DockDragProxyContent: View {
    let icon: NSImage?
    let title: String
    let configuration: DockConfiguration

    private var iconSide: CGFloat {
        DockItemLayout.iconSide(for: configuration)
    }

    var body: some View {
        VStack(spacing: 0) {
            iconView
                .frame(width: iconSide, height: iconSide)
            if configuration.showsWindowTitles, !title.isEmpty {
                TitleCapsule(
                    text: title,
                    maximumWidth: DockItemLayout.titleMaximumWidth(for: configuration),
                    verticalPadding: 0,
                    scrolls: false
                )
                .padding(.top, DockItemLayout.badgeInset)
            }
        }
        .fixedSize()
    }

    @ViewBuilder
    private var iconView: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(systemName: "app")
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }
}
