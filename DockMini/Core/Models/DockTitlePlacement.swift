import CoreGraphics

enum DockTitlePlacement {
    static let gap: CGFloat = 8
    static let screenMargin: CGFloat = 4

    /// Places a title outside the Dock panel, beside the icon's center line: above a bottom dock, or beside a side dock.
    static func origin(
        size: CGSize,
        anchor: CGRect,
        dockFrame: CGRect,
        edge: DockEdge,
        visibleFrame: CGRect
    ) -> CGPoint {
        let proposed: CGPoint
        switch edge {
        case .bottom:
            proposed = CGPoint(x: anchor.midX - size.width / 2, y: dockFrame.maxY + gap)
        case .left:
            proposed = CGPoint(x: dockFrame.maxX + gap, y: anchor.midY - size.height / 2)
        case .right:
            proposed = CGPoint(x: dockFrame.minX - gap - size.width, y: anchor.midY - size.height / 2)
        }
        let inset = visibleFrame.insetBy(dx: screenMargin, dy: screenMargin)
        return CGPoint(
            x: min(max(proposed.x, inset.minX), max(inset.minX, inset.maxX - size.width)),
            y: min(max(proposed.y, inset.minY), max(inset.minY, inset.maxY - size.height))
        )
    }
}
