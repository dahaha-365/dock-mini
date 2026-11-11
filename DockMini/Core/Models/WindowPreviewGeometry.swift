import Foundation

enum WindowPreviewGeometry {
    static let minimumAspectRatio = 0.25
    static let maximumAspectRatio = 4.0
    static let panelHeaderHeight = 56.0
    static let screenMargin = 12.0

    static func normalizedAspectRatio(_ imageAspectRatio: Double) -> Double {
        min(max(imageAspectRatio.isFinite ? imageAspectRatio : 1, minimumAspectRatio), maximumAspectRatio)
    }

    static func frame(
        dockFrame: CGRect,
        visibleFrame: CGRect,
        edge: DockEdge,
        preferredWidth: Double,
        imageAspectRatio: Double,
        preferredHeight: Double? = nil,
        anchorFrame: CGRect? = nil
    ) -> CGRect {
        let margin = screenMargin
        let gap = 12.0
        let aspectRatio = normalizedAspectRatio(imageAspectRatio)
        let availableWidth = max(1, visibleFrame.width - margin * 2)
        let availableHeight = max(1, visibleFrame.height - margin * 2)
        let maxImageHeight = max(1, availableHeight - panelHeaderHeight)
        let widthLimit = preferredHeight == nil ? maxImageHeight * aspectRatio : availableWidth
        let width = min(max(1, preferredWidth), availableWidth, widthLimit)
        let automaticHeight = min(maxImageHeight, width / aspectRatio) + panelHeaderHeight
        let requestedHeight = preferredHeight.map { min(max($0, panelHeaderHeight + 1), availableHeight) }
        let height = min(requestedHeight ?? automaticHeight, availableHeight)
        let x: CGFloat
        let y: CGFloat

        let anchor = anchorFrame ?? dockFrame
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
