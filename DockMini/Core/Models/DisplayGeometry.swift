import CoreGraphics
import Foundation

struct DisplayGeometry: Equatable, Sendable {
    let identifier: UInt32
    let frame: CGRect
    let visibleFrame: CGRect
    let coreGraphicsBounds: CGRect

    func contains(coreGraphicsPoint point: CGPoint) -> Bool {
        coreGraphicsBounds.contains(point)
    }

    func appKitPoint(fromCoreGraphics point: CGPoint) -> CGPoint {
        CGPoint(
            x: frame.minX + point.x - coreGraphicsBounds.minX,
            y: frame.maxY - (point.y - coreGraphicsBounds.minY)
        )
    }

    func appKitRect(fromCoreGraphics rect: CGRect) -> CGRect {
        CGRect(
            x: frame.minX + rect.minX - coreGraphicsBounds.minX,
            y: frame.maxY - (rect.maxY - coreGraphicsBounds.minY),
            width: rect.width,
            height: rect.height
        )
    }

    func coreGraphicsRect(fromAppKit rect: CGRect) -> CGRect {
        CGRect(
            x: coreGraphicsBounds.minX + rect.minX - frame.minX,
            y: coreGraphicsBounds.minY + frame.maxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}

enum DisplayGeometryResolver {
    static func display(atCoreGraphicsPoint point: CGPoint, among displays: [DisplayGeometry]) -> DisplayGeometry? {
        displays.first { $0.contains(coreGraphicsPoint: point) }
    }
}

enum DockEdgeSnapResolver {
    static let edgeClearance: CGFloat = 24
    /// A panel end this close to a screen end sits in a corner, so it is pulled back by `edgeClearance`.
    /// Anywhere else the released position is kept exactly.
    static let cornerTolerance: CGFloat = 8

    static func edge(for frame: CGRect, in visibleFrame: CGRect) -> DockEdge {
        let distances: [(DockEdge, CGFloat)] = [
            (.left, abs(frame.minX - visibleFrame.minX)),
            (.right, abs(visibleFrame.maxX - frame.maxX)),
            (.bottom, abs(frame.minY - visibleFrame.minY))
        ]
        return distances.min { $0.1 < $1.1 }?.0 ?? .left
    }

    static func snappedFrame(
        for frame: CGRect,
        edge: DockEdge,
        configuration: DockConfiguration,
        in visibleFrame: CGRect,
        itemCount: Int = 0
    ) -> CGRect {
        var targetConfiguration = configuration
        targetConfiguration.edge = edge
        let length = DockPanelGeometry.panelLength(
            for: targetConfiguration,
            itemCount: itemCount,
            visibleFrame: visibleFrame
        )
        let thickness = min(targetConfiguration.thickness, edge == .bottom ? visibleFrame.height : visibleFrame.width)
        switch edge {
        case .left:
            let y = placedOrigin(frame.midY - length / 2, minimum: visibleFrame.minY, extent: visibleFrame.height, length: length)
            return CGRect(x: visibleFrame.minX, y: y, width: thickness, height: length)
        case .right:
            let y = placedOrigin(frame.midY - length / 2, minimum: visibleFrame.minY, extent: visibleFrame.height, length: length)
            return CGRect(x: visibleFrame.maxX - thickness, y: y, width: thickness, height: length)
        case .bottom:
            let x = placedOrigin(frame.midX - length / 2, minimum: visibleFrame.minX, extent: visibleFrame.width, length: length)
            return CGRect(x: x, y: visibleFrame.minY, width: length, height: thickness)
        }
    }

    static func normalizedPosition(for frame: CGRect, edge: DockEdge, in visibleFrame: CGRect) -> Double {
        let origin: CGFloat
        let axisMinimum: CGFloat
        let axisExtent: CGFloat
        let length: CGFloat
        switch edge {
        case .left, .right:
            origin = frame.minY
            axisMinimum = visibleFrame.minY
            axisExtent = visibleFrame.height
            length = frame.height
        case .bottom:
            origin = frame.minX
            axisMinimum = visibleFrame.minX
            axisExtent = visibleFrame.width
            length = frame.width
        }
        let available = axisExtent - length
        guard available > 0 else { return 0 }
        return Double(min(max((origin - axisMinimum) / available, 0), 1))
    }

    /// Along-axis origin for a normalized position. The full range is usable; corner positions are pulled back.
    static func axisOrigin(normalized: Double, minimum: CGFloat, extent: CGFloat, length: CGFloat) -> CGFloat {
        let available = max(extent - length, 0)
        let proposed = minimum + available * CGFloat(min(max(normalized, 0), 1))
        return placedOrigin(proposed, minimum: minimum, extent: extent, length: length)
    }

    static func configuration(
        from frame: CGRect,
        existing: DockConfiguration,
        edge: DockEdge,
        visibleFrame: CGRect,
        itemCount: Int = 0
    ) -> DockConfiguration {
        var configuration = existing
        configuration.edge = edge
        configuration.edgePosition = normalizedPosition(for: snappedFrame(
            for: frame,
            edge: edge,
            configuration: configuration,
            in: visibleFrame,
            itemCount: itemCount
        ), edge: edge, in: visibleFrame)
        return configuration.validated()
    }

    static func placedOrigin(_ proposed: CGFloat, minimum: CGFloat, extent: CGFloat, length: CGFloat) -> CGFloat {
        let maximum = minimum + max(extent - length, 0)
        let clearance = min(edgeClearance, max((extent - length) / 2, 0))
        let clamped = min(max(proposed, minimum), maximum)
        if clamped - minimum <= cornerTolerance {
            return min(minimum + clearance, maximum)
        }
        if maximum - clamped <= cornerTolerance {
            return max(maximum - clearance, minimum)
        }
        return clamped
    }
}
