import CoreGraphics
import Foundation

enum WindowPreviewGeometry {
    static let minimumAspectRatio = 0.25
    static let maximumAspectRatio = 4.0
    /// Matches the preview content's padding on each side.
    static let contentPadding = 8.0
    /// Gap between the header and the image.
    static let headerSpacing = 8.0
    /// Fixed header box (app name line plus window title line), so the layout never depends on measuring text.
    static let headerAreaHeight = 34.0
    /// Everything except the image area: padding, header box and the gap below it.
    static let chromeHeight = 2 * contentPadding + headerAreaHeight + headerSpacing
    static let screenMargin = 12.0

    struct Layout: Equatable {
        let panelWidth: Double
        let imageSize: CGSize
        let panelHeight: Double
    }

    static func normalizedAspectRatio(_ imageAspectRatio: Double) -> Double {
        min(max(imageAspectRatio.isFinite ? imageAspectRatio : 1, minimumAspectRatio), maximumAspectRatio)
    }

    /// Image area and panel size for a measured header height. The image keeps its exact proportions and
    /// the panel is sized to it, so the image fills the panel with no leftover area.
    static func layout(
        preferredWidth: Double,
        imageAspectRatio: Double,
        chromeHeight: Double,
        availableWidth: Double,
        availableHeight: Double,
        preferredHeight: Double?
    ) -> Layout {
        let aspectRatio = normalizedAspectRatio(imageAspectRatio)
        let horizontalChrome = 2 * contentPadding
        let width = min(max(1, preferredWidth), availableWidth)
        let imageWidth = max(1, width - horizontalChrome)

        if let preferredHeight {
            let height = min(max(preferredHeight, chromeHeight + 1), availableHeight)
            let imageArea = fit(aspectRatio, width: imageWidth, height: max(1, height - chromeHeight))
            return Layout(panelWidth: width, imageSize: imageArea, panelHeight: height)
        }

        let maxImageHeight = max(1, availableHeight - chromeHeight)
        let imageArea = fit(aspectRatio, width: imageWidth, height: maxImageHeight)
        return Layout(
            panelWidth: imageArea.width + horizontalChrome,
            imageSize: imageArea,
            panelHeight: imageArea.height + chromeHeight
        )
    }

    /// Largest size with the given aspect ratio that fits inside width x height.
    static func fit(_ aspectRatio: Double, width: Double, height: Double) -> CGSize {
        if width / aspectRatio <= height {
            return CGSize(width: width, height: width / aspectRatio)
        }
        return CGSize(width: height * aspectRatio, height: height)
    }

    static func frame(
        dockFrame: CGRect,
        visibleFrame: CGRect,
        edge: DockEdge,
        preferredWidth: Double,
        imageAspectRatio: Double,
        preferredHeight: Double? = nil,
        anchorFrame: CGRect? = nil,
        chromeHeight: Double = chromeHeight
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
