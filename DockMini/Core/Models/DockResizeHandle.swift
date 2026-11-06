import Foundation
import AppKit

enum DockResizeHandle: Equatable, Sendable {
    case none
    case top
    case right
    case bottom
    case left
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
}

enum DockResizeCursorStyle: Sendable {
    case horizontal
    case vertical
    case diagonalNorthWestSouthEast
    case diagonalNorthEastSouthWest
    case openHand
}

struct DockResizeCursorRegion: Equatable, Sendable {
    let rect: CGRect
    let handle: DockResizeHandle
}

enum DockResizeSessionEvent: Sendable {
    case began(DockResizeHandle)
    case changed(DockResizeHandle, CGSize)
    case ended
}

struct DockResizeSession: Sendable {
    private(set) var activeHandle: DockResizeHandle?

    mutating func handle(_ event: DockResizeSessionEvent) -> (DockResizeHandle, CGSize)? {
        switch event {
        case let .began(handle):
            activeHandle = handle
            return (handle, .zero)
        case let .changed(handle, delta):
            guard activeHandle == handle else { return nil }
            return (handle, delta)
        case .ended:
            guard activeHandle != nil else { return nil }
            activeHandle = nil
            return (.none, .zero)
        }
    }
}

enum DockResizeCursorResolver {
    static func cursorRegions(
        size: CGSize,
        edge: DockEdge,
        revealStrip: Double
    ) -> [DockResizeCursorRegion] {
        let width = size.width
        let height = size.height
        let isVerticalDock = edge != .bottom
        let thickness = isVerticalDock ? width : height
        let length = isVerticalDock ? height : width
        let resizeDepth = min(max(CGFloat(revealStrip + 16), 24), thickness)
        let cornerDepth = min(28, length / 3)
        let shortEdgeDepth = min(16, length / 3)

        guard width > 0, height > 0 else { return [] }

        if isVerticalDock {
            let innerStart = edge == .left ? width - resizeDepth : 0
            let shortEdgeWidth = width - resizeDepth
            let upperCorner: DockResizeHandle = edge == .left ? .topRight : .topLeft
            let lowerCorner: DockResizeHandle = edge == .left ? .bottomRight : .bottomLeft
            return [
                DockResizeCursorRegion(rect: CGRect(x: innerStart, y: 0, width: resizeDepth, height: cornerDepth), handle: upperCorner),
                DockResizeCursorRegion(rect: CGRect(x: innerStart, y: height - cornerDepth, width: resizeDepth, height: cornerDepth), handle: lowerCorner),
                DockResizeCursorRegion(rect: CGRect(x: 0, y: 0, width: shortEdgeWidth, height: shortEdgeDepth), handle: .top),
                DockResizeCursorRegion(rect: CGRect(x: 0, y: height - shortEdgeDepth, width: shortEdgeWidth, height: shortEdgeDepth), handle: .bottom),
                DockResizeCursorRegion(rect: CGRect(x: innerStart, y: cornerDepth, width: resizeDepth, height: max(0, height - cornerDepth * 2)), handle: edge == .left ? .right : .left)
            ]
        }

        let leftCornerWidth = cornerDepth
        let rightCornerX = width - cornerDepth
        return [
            DockResizeCursorRegion(rect: CGRect(x: 0, y: 0, width: leftCornerWidth, height: resizeDepth), handle: .topLeft),
            DockResizeCursorRegion(rect: CGRect(x: rightCornerX, y: 0, width: cornerDepth, height: resizeDepth), handle: .topRight),
            DockResizeCursorRegion(rect: CGRect(x: 0, y: resizeDepth, width: shortEdgeDepth, height: max(0, height - resizeDepth)), handle: .left),
            DockResizeCursorRegion(rect: CGRect(x: width - shortEdgeDepth, y: resizeDepth, width: shortEdgeDepth, height: max(0, height - resizeDepth)), handle: .right),
            DockResizeCursorRegion(rect: CGRect(x: cornerDepth, y: 0, width: max(0, width - cornerDepth * 2), height: resizeDepth), handle: .top)
        ]
    }

    static func handle(
        at point: CGPoint,
        size: CGSize,
        edge: DockEdge,
        revealStrip: Double
    ) -> DockResizeHandle? {
        cursorRegions(size: size, edge: edge, revealStrip: revealStrip)
            .first(where: { $0.rect.contains(point) })?
            .handle
    }

    static func style(for handle: DockResizeHandle, edge: DockEdge) -> DockResizeCursorStyle {
        switch DockResizeResolver.mode(for: handle, edge: edge) {
        case .lengthAndThickness:
            switch handle {
            case .topLeft, .bottomRight: .diagonalNorthWestSouthEast
            case .topRight, .bottomLeft: .diagonalNorthEastSouthWest
            default: .horizontal
            }
        case .length:
            edge == .bottom ? .horizontal : .vertical
        case .thickness:
            edge == .bottom ? .vertical : .horizontal
        }
    }

    static func nativeCursor(for style: DockResizeCursorStyle) -> NSCursor {
        switch style {
        case .horizontal:
            if #available(macOS 15.0, *) { return .columnResize(directions: .all) }
            return .resizeLeftRight
        case .vertical:
            if #available(macOS 15.0, *) { return .rowResize(directions: .all) }
            return .resizeUpDown
        case .diagonalNorthWestSouthEast, .diagonalNorthEastSouthWest:
            if #available(macOS 15.0, *) {
                let position: NSCursor.FrameResizePosition = style == .diagonalNorthWestSouthEast ? .topLeft : .topRight
                return .frameResize(position: position, directions: .all)
            }
            return .resizeLeftRight
        case .openHand:
            return .openHand
        }
    }

}

enum DockResizeMode: Equatable, Sendable {
    case length
    case thickness
    case lengthAndThickness
}

enum DockResizeResolver {
    static func origin(
        for handle: DockResizeHandle,
        edge: DockEdge,
        previousFrame: CGRect,
        newLength: CGFloat
    ) -> CGFloat {
        switch edge {
        case .left, .right:
            let isTopHandle = handle == .top || handle == .topLeft || handle == .topRight
            return isTopHandle ? previousFrame.minY : previousFrame.maxY - newLength
        case .bottom:
            let isLeftHandle = handle == .left || handle == .topLeft || handle == .bottomLeft
            return isLeftHandle ? previousFrame.maxX - newLength : previousFrame.minX
        }
    }

    static func mode(for handle: DockResizeHandle, edge: DockEdge) -> DockResizeMode {
        switch edge {
        case .left:
            switch handle {
            case .none: .length
            case .top, .bottom: .length
            case .right: .thickness
            case .topRight, .bottomRight: .lengthAndThickness
            case .left, .topLeft, .bottomLeft: .length
            }
        case .right:
            switch handle {
            case .none: .length
            case .top, .bottom: .length
            case .left: .thickness
            case .topLeft, .bottomLeft: .lengthAndThickness
            case .right, .topRight, .bottomRight: .length
            }
        case .bottom:
            switch handle {
            case .none: .length
            case .left, .right: .length
            case .top: .thickness
            case .topLeft, .topRight: .lengthAndThickness
            case .bottom, .bottomLeft, .bottomRight: .length
            }
        }
    }
}
