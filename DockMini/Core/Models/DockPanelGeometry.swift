import Foundation

enum DockPanelGeometry {
    static func hiddenEdge(for edge: DockEdge, panelFrame: CGRect, in screenFrame: CGRect) -> DockEdge {
        edge
    }

    /// The configured length grows to fit the pinned items, but never past the visible edge minus clearance.
    static func panelLength(for configuration: DockConfiguration, itemCount: Int, visibleFrame: CGRect) -> CGFloat {
        let visibleLength = configuration.edge == .bottom ? visibleFrame.width : visibleFrame.height
        let maximum = max(visibleLength - 2 * DockEdgeSnapResolver.edgeClearance, 0)
        let required = DockItemLayout.requiredLength(itemCount: itemCount, for: configuration)
        guard required > configuration.dockLength else { return configuration.dockLength }
        return min(required, maximum)
    }

    static func frame(
        for configuration: DockConfiguration,
        in visibleFrame: CGRect,
        screenFrame: CGRect? = nil,
        revealed: Bool = true,
        itemCount: Int = 0
    ) -> CGRect {
        let configuration = configuration.validated()
        let screenFrame = screenFrame ?? visibleFrame
        let length: CGFloat
        let thickness: CGFloat
        let rect: CGRect
        let panelLength = panelLength(for: configuration, itemCount: itemCount, visibleFrame: visibleFrame)

        switch configuration.edge {
        case .left:
            length = min(panelLength, visibleFrame.height)
            thickness = min(configuration.thickness, visibleFrame.width)
            let clearance = min(DockEdgeSnapResolver.edgeClearance, max((visibleFrame.height - length) / 2, 0))
            rect = CGRect(
                x: screenFrame.minX,
                y: visibleFrame.minY + clearance + (visibleFrame.height - length - 2 * clearance) * configuration.edgePosition,
                width: thickness,
                height: length
            )
        case .right:
            length = min(panelLength, visibleFrame.height)
            thickness = min(configuration.thickness, visibleFrame.width)
            let clearance = min(DockEdgeSnapResolver.edgeClearance, max((visibleFrame.height - length) / 2, 0))
            rect = CGRect(
                x: screenFrame.maxX - thickness,
                y: visibleFrame.minY + clearance + (visibleFrame.height - length - 2 * clearance) * configuration.edgePosition,
                width: thickness,
                height: length
            )
        case .bottom:
            length = min(panelLength, visibleFrame.width)
            thickness = min(configuration.thickness, visibleFrame.height)
            let clearance = min(DockEdgeSnapResolver.edgeClearance, max((visibleFrame.width - length) / 2, 0))
            rect = CGRect(
                x: visibleFrame.minX + clearance + (visibleFrame.width - length - 2 * clearance) * configuration.edgePosition,
                y: screenFrame.minY,
                width: length,
                height: thickness
            )
        }

        guard !revealed else { return rect }

        let revealWidth = min(configuration.revealStrip, configuration.thickness)
        let hiddenEdge = hiddenEdge(for: configuration.edge, panelFrame: rect, in: screenFrame)
        switch hiddenEdge {
        case .left:
            return CGRect(x: screenFrame.minX - rect.width + revealWidth, y: rect.minY, width: rect.width, height: rect.height)
        case .right:
            return CGRect(x: screenFrame.maxX - revealWidth, y: rect.minY, width: rect.width, height: rect.height)
        case .bottom:
            return CGRect(x: rect.minX, y: screenFrame.minY - rect.height + revealWidth, width: rect.width, height: rect.height)
        }
    }
}
