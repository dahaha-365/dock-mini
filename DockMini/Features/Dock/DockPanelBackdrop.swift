import CoreGraphics

/// The surface the dock panel is drawn on.
enum DockPanelBackdrop: Equatable, Sendable {
    /// Liquid Glass, offered from macOS 26.
    case glass
    /// The system material used on earlier systems.
    case material

    /// The radius every part of the panel rounds its corners with: the hosting view clip, the
    /// surface shape and the blank move area. One value keeps them from drifting apart.
    static let cornerRadius: CGFloat = 16

    /// A system that offers Liquid Glass renders the panel with it, so the panel is a system
    /// surface instead of an imitation. Every other system keeps the material.
    static func backdrop(isGlassAvailable: Bool) -> DockPanelBackdrop {
        isGlassAvailable ? .glass : .material
    }
}
