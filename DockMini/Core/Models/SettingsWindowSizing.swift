import CoreGraphics

enum SettingsWindowSizing {
    static let screenHeightFraction: CGFloat = 0.66
    static let minimumContentHeight: CGFloat = 420

    static func defaultContentHeight(forScreenHeight screenHeight: CGFloat) -> CGFloat {
        max(minimumContentHeight, (screenHeight * screenHeightFraction).rounded())
    }
}
