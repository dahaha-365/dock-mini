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
        in visibleFrame: CGRect
    ) -> CGRect {
        let length = min(configuration.dockLength, edge == .bottom ? visibleFrame.width : visibleFrame.height)
        let thickness = min(configuration.thickness, edge == .bottom ? visibleFrame.height : visibleFrame.width)
        switch edge {
        case .left:
            let y = boundedOrigin(frame.midY - length / 2, minimum: visibleFrame.minY, extent: visibleFrame.height, length: length)
            return CGRect(x: visibleFrame.minX, y: y, width: thickness, height: length)
        case .right:
            let y = boundedOrigin(frame.midY - length / 2, minimum: visibleFrame.minY, extent: visibleFrame.height, length: length)
            return CGRect(x: visibleFrame.maxX - thickness, y: y, width: thickness, height: length)
        case .bottom:
            let x = boundedOrigin(frame.midX - length / 2, minimum: visibleFrame.minX, extent: visibleFrame.width, length: length)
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
        let clearance = min(edgeClearance, max((axisExtent - length) / 2, 0))
        let available = max(axisExtent - length - 2 * clearance, 1)
        return Double(min(max((origin - axisMinimum - clearance) / available, 0), 1))
    }

    static func configuration(
        from frame: CGRect,
        existing: DockConfiguration,
        edge: DockEdge,
        visibleFrame: CGRect
    ) -> DockConfiguration {
        var configuration = existing
        configuration.edge = edge
        configuration.edgePosition = normalizedPosition(for: snappedFrame(
            for: frame,
            edge: edge,
            configuration: existing,
            in: visibleFrame
        ), edge: edge, in: visibleFrame)
        return configuration.validated()
    }

    private static func boundedOrigin(_ proposed: CGFloat, minimum: CGFloat, extent: CGFloat, length: CGFloat) -> CGFloat {
        let clearance = min(edgeClearance, max((extent - length) / 2, 0))
        return min(max(proposed, minimum + clearance), minimum + extent - length - clearance)
    }
}
