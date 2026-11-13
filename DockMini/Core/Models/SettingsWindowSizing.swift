import CoreGraphics

enum SettingsWindowSizing {
    static let screenHeightFraction: CGFloat = 0.66
    static let heightMultiplier: CGFloat = 1.6
    static let minimumContentHeight: CGFloat = 420
    static let visibleFrameAllowance: CGFloat = 48

    /// Expands the prior default by the requested multiplier, but keeps the title bar and content on-screen.
    static func defaultContentHeight(
        forScreenHeight screenHeight: CGFloat,
        maximumContentHeight: CGFloat? = nil
    ) -> CGFloat {
        let previousDefault = max(minimumContentHeight, screenHeight * screenHeightFraction)
        let expanded = (previousDefault * heightMultiplier).rounded()
        guard let maximumContentHeight else { return expanded }
        return min(expanded, max(minimumContentHeight, maximumContentHeight))
    }
}
