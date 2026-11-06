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
    static func handle(
        at point: CGPoint,
        size: CGSize,
        edge: DockEdge,
        revealStrip: Double
    ) -> DockResizeHandle? {
        let isVerticalDock = edge != .bottom
        let majorAxis = isVerticalDock ? size.height : size.width
        let corner = min(24, majorAxis / 3)
        let exposedDepth = min(CGFloat(revealStrip + 8), isVerticalDock ? size.width : size.height)

        if isVerticalDock {
            let onExposedSide = edge == .left ? point.x >= size.width - exposedDepth : point.x <= exposedDepth
            let nearEnd = point.y <= corner || point.y >= size.height - corner
            if !onExposedSide && point.y <= 10 { return .top }
            if !onExposedSide && point.y >= size.height - 10 { return .bottom }
            if onExposedSide && nearEnd && point.y <= corner {
                return edge == .left ? .topRight : .topLeft
            }
            if onExposedSide && nearEnd && point.y >= size.height - corner {
                return edge == .left ? .bottomRight : .bottomLeft
            }
            guard onExposedSide else { return nil }
            return edge == .left ? .right : .left
        }

        if point.y <= exposedDepth && point.x <= corner { return .topLeft }
        if point.y <= exposedDepth && point.x >= size.width - corner { return .topRight }
        if point.x <= 10 { return .left }
        if point.x >= size.width - 10 { return .right }
        if point.y <= exposedDepth { return .top }
        return nil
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
