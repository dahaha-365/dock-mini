import AppKit
import SwiftUI

/// Severity of a toast notice. The level decides the symbol, the tint and the background.
enum ToastLevel: Equatable, Sendable {
    case info
    case success
    case warning
    case error

    var symbolName: String {
        switch self {
        case .info: "info.circle"
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }

    var tint: Color {
        switch self {
        case .info: .secondary
        case .success: .green
        case .warning: .orange
        case .error: .red
        }
    }

    /// The level colour as an AppKit colour, used to tint the glass backdrop. The strength matches
    /// `tintOpacity`, so the glass keeps its refraction instead of being painted over.
    var tintNSColor: NSColor {
        NSColor(tint).withAlphaComponent(tintOpacity)
    }

    /// Strength of the level colour over the material. The material keeps the system blur and
    /// transparency; the colour only tints it.
    var tintOpacity: Double {
        switch self {
        case .info: 0.12
        case .success: 0.14
        case .warning: 0.18
        case .error: 0.20
        }
    }

    /// The level that reports a drag monitor status.
    static func level(for status: DragMonitorStatus) -> ToastLevel {
        switch status {
        case .inputMonitoringRequired, .accessibilityDenied, .eventTapUnavailable, .eventTapDisabled:
            return .error
        case .windowNotPinned, .windowNoLongerAvailable, .windowAlreadyPinned, .outsideDropTarget:
            return .warning
        case .stopped, .listening, .previewUnavailable:
            return .info
        }
    }
}

/// Brief, non-interactive notice shown at the top of the screen; never inside the Dock panel.
///
/// The background is an AppKit visual effect view, so the material is rendered by the system and
/// its rounded edge stays smooth. A SwiftUI material inside a transparent panel leaves a dark rim
/// where the corner antialiasing blends with the panel background.
@MainActor
final class ToastPresenter {
    private static let visibleDuration: Duration = .seconds(2.2)
    private static let fadeDuration: TimeInterval = 0.25

    private let panel: NSPanel
    private let backdrop: ToastBackdropSurface
    private let hostingView: NSHostingView<ToastView>
    private var dismissTask: Task<Void, Never>?

    init() {
        panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        let hosting = NSHostingView(rootView: ToastView(message: "", level: .info, drawsTint: true))
        hostingView = hosting

        let surface: ToastBackdropSurface
        if #available(macOS 26.0, *) {
            surface = ToastGlassBackdrop()
        } else {
            surface = ToastVisualEffectBackdrop()
        }
        backdrop = surface
        panel.hasShadow = surface.wantsPanelShadow
        surface.embed(hosting)
        panel.contentView = surface.view
    }

    func show(_ message: String, level: ToastLevel = .info) {
        dismissTask?.cancel()
        hostingView.rootView = ToastView(message: message, level: level, drawsTint: !backdrop.carriesTint)
        let size = hostingView.fittingSize
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 48)
        panel.alphaValue = 1
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        backdrop.apply(size: size, tint: level.tintNSColor)
        hostingView.frame = backdrop.view.bounds
        panel.orderFrontRegardless()
        dismissTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: Self.visibleDuration)
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = Self.fadeDuration
                self.panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.panel.alphaValue == 0 else { return }
                    self.panel.orderOut(nil)
                }
            })
        }
    }

    func hide() {
        dismissTask?.cancel()
        panel.orderOut(nil)
    }
}

private struct ToastView: View {
    let message: String
    let level: ToastLevel
    /// The glass backdrop carries the level tint itself; a visual effect view does not.
    let drawsTint: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: level.symbolName)
                .resizable()
                .interpolation(.high)
                .frame(width: 18, height: 18)
                .foregroundStyle(level.tint)
                .accessibilityHidden(true)
            Text(message)
                .font(.callout)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: 420)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        // The surface is drawn by the AppKit backdrop underneath; this is only the level tint, and
        // only where the backdrop cannot carry it.
        .background {
            if drawsTint {
                Capsule()
                    .fill(level.tint.opacity(level.tintOpacity))
            }
        }
        .fixedSize()
    }
}

/// The surface under a toast. A glass view renders the toast from macOS 26; earlier systems keep
/// the visual effect view.
@MainActor
private protocol ToastBackdropSurface: AnyObject {
    var view: NSView { get }
    /// Whether the surface carries the level tint itself.
    var carriesTint: Bool { get }
    /// Whether the panel draws the system window shadow on top of the surface.
    var wantsPanelShadow: Bool { get }
    func embed(_ content: NSView)
    func apply(size: NSSize, tint: NSColor)
}

/// The visual effect view used on systems without Liquid Glass.
@MainActor
private final class ToastVisualEffectBackdrop: ToastBackdropSurface {
    private let effectView: NSVisualEffectView
    var view: NSView { effectView }
    let carriesTint = false
    let wantsPanelShadow = true

    init() {
        let effectView = NSVisualEffectView()
        effectView.material = .hudWindow
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.wantsLayer = true
        self.effectView = effectView
    }

    func embed(_ content: NSView) {
        effectView.addSubview(content)
    }

    func apply(size: NSSize, tint: NSColor) {
        effectView.frame = NSRect(origin: .zero, size: size)
        // A capsule is a pill: the corner radius is half the height.
        effectView.layer?.cornerRadius = size.height / 2
        effectView.layer?.masksToBounds = true
    }
}

/// The Liquid Glass surface used from macOS 26. The glass carries the level tint, so the content
/// keeps no drawn background and the system refraction stays visible.
@available(macOS 26.0, *)
@MainActor
private final class ToastGlassBackdrop: ToastBackdropSurface {
    /// Clips the glass to the pill. The glass view rounds its own corners, but it does not clip
    /// what it draws outside them, and the panel is a transparent rectangle: without this clip the
    /// corners outside the pill show the glass backing as a dark rim.
    private let clipView = NSView()
    private let glassView: NSGlassEffectView
    var view: NSView { clipView }
    let carriesTint = true
    let wantsPanelShadow = false

    init() {
        clipView.wantsLayer = true
        clipView.layer?.masksToBounds = true
        let glass = NSGlassEffectView()
        glass.style = .regular
        glassView = glass
        clipView.addSubview(glass)
    }

    func embed(_ content: NSView) {
        glassView.contentView = content
    }

    func apply(size: NSSize, tint: NSColor) {
        clipView.frame = NSRect(origin: .zero, size: size)
        // A capsule is a pill: the corner radius is half the height.
        clipView.layer?.cornerRadius = size.height / 2
        glassView.frame = clipView.bounds
        glassView.cornerRadius = size.height / 2
        glassView.tintColor = tint
    }
}
