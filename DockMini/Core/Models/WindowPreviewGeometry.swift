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
    /// The panel is never taller than this fraction of its width.
    static let maximumHeightRatio = 0.75
    /// Duration shared by the window frame and the content when the preview changes size.
    static let transitionDuration: TimeInterval = 0.2

    struct Layout: Equatable {
        let panelSize: CGSize
        let imageSize: CGSize
    }

    static func normalizedAspectRatio(_ imageAspectRatio: Double) -> Double {
        min(max(imageAspectRatio.isFinite ? imageAspectRatio : 1, minimumAspectRatio), maximumAspectRatio)
    }

    /// The image fills the panel width first. A short image shrinks the panel's height to fit it. A tall image
    /// is capped at three quarters of the width, and the image itself shrinks to fit inside that height.
    /// `fixedPanelHeight` (manual height setting) replaces the automatic height.
    static func layout(
        panelWidth: Double,
        imageAspectRatio: Double,
        availableWidth: Double,
        availableHeight: Double,
        fixedPanelHeight: Double? = nil
    ) -> Layout {
        let aspectRatio = normalizedAspectRatio(imageAspectRatio)
        let width = min(max(1, panelWidth), availableWidth)
        let imageWidth = max(1, width - 2 * contentPadding)
        if let fixedPanelHeight {
            let height = min(max(fixedPanelHeight, chromeHeight + 1), availableHeight)
            let image = fit(aspectRatio, width: imageWidth, height: max(1, height - chromeHeight))
            return Layout(panelSize: CGSize(width: width, height: height), imageSize: image)
        }
        let maximumPanelHeight = min(availableHeight, width * maximumHeightRatio)
        let image = fit(aspectRatio, width: imageWidth, height: max(1, maximumPanelHeight - chromeHeight))
        return Layout(
            panelSize: CGSize(width: width, height: image.height + chromeHeight),
            imageSize: image
        )
    }

    /// Largest size with the given aspect ratio that fits inside width x height.
    static func fit(_ aspectRatio: Double, width: Double, height: Double) -> CGSize {
        if width / aspectRatio <= height {
            return CGSize(width: width, height: width / aspectRatio)
        }
        return CGSize(width: height * aspectRatio, height: height)
    }

    /// Places a panel of `panelSize` beside the Dock, centered on the hovered icon's center line when given.
    static func frame(
        dockFrame: CGRect,
        visibleFrame: CGRect,
        edge: DockEdge,
        panelSize: CGSize,
        anchorFrame: CGRect? = nil
    ) -> CGRect {
        let margin = screenMargin
        let gap = 12.0
        let anchor = anchorFrame ?? dockFrame
        let x: CGFloat
        let y: CGFloat
        switch edge {
        case .left:
            x = dockFrame.maxX + gap
            y = anchor.midY - panelSize.height / 2
        case .right:
            x = dockFrame.minX - panelSize.width - gap
            y = anchor.midY - panelSize.height / 2
        case .bottom:
            x = anchor.midX - panelSize.width / 2
            y = dockFrame.maxY + gap
        }
        return CGRect(
            x: min(max(x, visibleFrame.minX + margin), visibleFrame.maxX - panelSize.width - margin),
            y: min(max(y, visibleFrame.minY + margin), visibleFrame.maxY - panelSize.height - margin),
            width: panelSize.width,
            height: panelSize.height
        )
    }
}
