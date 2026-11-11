import Foundation

enum WindowPreviewGeometry {
    static let minimumAspectRatio = 0.25
    static let maximumAspectRatio = 4.0
    /// Matches the preview content: 8 pt padding on each side.
    static let contentPadding = 8.0
    /// Header line heights, matching the caption and caption2 text styles plus their spacing.
    static let appNameLineHeight = 16.0
    static let windowTitleLineHeight = 16.0
    static let headerSpacing = 8.0
    static let panelHeaderHeight = 56.0
    static let screenMargin = 12.0

    static func normalizedAspectRatio(_ imageAspectRatio: Double) -> Double {
        min(max(imageAspectRatio.isFinite ? imageAspectRatio : 1, minimumAspectRatio), maximumAspectRatio)
    }

    /// Height taken by everything except the image: padding plus the header, when present.
    static func contentChromeHeight(hasAppName: Bool, hasWindowTitle: Bool) -> Double {
        let headerHeight = hasAppName
            ? appNameLineHeight + (hasWindowTitle ? windowTitleLineHeight : 0) + headerSpacing
            : 0
        return 2 * contentPadding + headerHeight
    }

    static func frame(
        dockFrame: CGRect,
        visibleFrame: CGRect,
        edge: DockEdge,
        preferredWidth: Double,
        imageAspectRatio: Double,
        preferredHeight: Double? = nil,
        anchorFrame: CGRect? = nil,
        chromeHeight: Double = panelHeaderHeight
    ) -> CGRect {
        let margin = screenMargin
        let gap = 12.0
        let aspectRatio = normalizedAspectRatio(imageAspectRatio)
        let horizontalChrome = 2 * contentPadding
        let availableWidth = max(1, visibleFrame.width - margin * 2)
        let availableHeight = max(1, visibleFrame.height - margin * 2)
        let maxImageHeight = max(1, availableHeight - chromeHeight)
        let widthLimit = preferredHeight == nil
            ? maxImageHeight * aspectRatio + horizontalChrome
            : availableWidth
        let width = min(max(1, preferredWidth), availableWidth, widthLimit)
        let imageWidth = max(1, width - horizontalChrome)
        // Automatic height is exactly the image plus its chrome, so the image fills the preview area.
        let automaticHeight = min(maxImageHeight, imageWidth / aspectRatio) + chromeHeight
        let requestedHeight = preferredHeight.map { min(max($0, chromeHeight + 1), availableHeight) }
        let height = min(requestedHeight ?? automaticHeight, availableHeight)
        let anchor = anchorFrame ?? dockFrame
        let x: CGFloat
        let y: CGFloat

        switch edge {
        case .left:
            x = dockFrame.maxX + gap
            y = anchor.midY - height / 2
        case .right:
            x = dockFrame.minX - width - gap
            y = anchor.midY - height / 2
        case .bottom:
            x = anchor.midX - width / 2
            y = dockFrame.maxY + gap
        }

        return CGRect(
            x: min(max(x, visibleFrame.minX + margin), visibleFrame.maxX - width - margin),
            y: min(max(y, visibleFrame.minY + margin), visibleFrame.maxY - height - margin),
            width: width,
            height: height
        )
    }
}
