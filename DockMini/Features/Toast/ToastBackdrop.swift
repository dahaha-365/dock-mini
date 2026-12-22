import AppKit

/// The surface a toast is drawn on.
enum ToastBackdrop: Equatable, Sendable {
    /// Liquid Glass, offered from macOS 26.
    case glass
    /// The visual effect view used on earlier systems.
    case visualEffect
}

/// Chooses the surface a toast uses on the running system.
enum ToastBackdropPolicy {
    /// Liquid Glass replaced the visual effect materials in macOS 26. A system that offers it uses
    /// the glass, so the toast is rendered by the system instead of imitating it; every other
    /// system keeps the visual effect view.
    static func backdrop(isGlassAvailable: Bool) -> ToastBackdrop {
        isGlassAvailable ? .glass : .visualEffect
    }

    /// Whether the running system offers Liquid Glass.
    static var isGlassAvailable: Bool { GlassAvailability.isAvailable }

    /// Whether the panel draws the system window shadow on top of the surface.
    ///
    /// The glass draws its own edge. A window shadow is shaped after the panel rectangle, so around
    /// a pill it darkens the corners outside the glass and reads as a dark rim.
    static func wantsPanelShadow(for backdrop: ToastBackdrop) -> Bool {
        backdrop == .visualEffect
    }
}
