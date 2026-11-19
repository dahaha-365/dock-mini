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
    private let container = NSView()
    private let effectView = NSVisualEffectView()
    private let hostingView = NSHostingView(rootView: ToastView(message: "", level: .info))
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
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        effectView.material = .hudWindow
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.wantsLayer = true

        container.wantsLayer = true
        container.addSubview(effectView)
        container.addSubview(hostingView)
        panel.contentView = container
    }

    func show(_ message: String, level: ToastLevel = .info) {
        dismissTask?.cancel()
        hostingView.rootView = ToastView(message: message, level: level)
        let size = hostingView.fittingSize
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 48)
        panel.alphaValue = 1
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        container.frame = NSRect(origin: .zero, size: size)
        effectView.frame = container.bounds
        // A capsule is a pill: the corner radius is half the height.
        effectView.layer?.cornerRadius = size.height / 2
        effectView.layer?.masksToBounds = true
        hostingView.frame = container.bounds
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
        // The material is drawn by the AppKit effect view underneath; this is only the level tint.
        .background {
            Capsule()
                .fill(level.tint.opacity(level.tintOpacity))
        }
        .fixedSize()
    }
}
