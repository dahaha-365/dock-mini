import CoreGraphics
import Foundation

enum DockInsertionIndicatorGeometry {
    static let thickness: CGFloat = 3

    static func rect(
        forInsertionAt index: Int,
        itemFrames: [CGRect],
        edge: DockEdge,
        spacing: CGFloat
    ) -> CGRect? {
        guard !itemFrames.isEmpty, index >= 0, index <= itemFrames.count else { return nil }
        let half = spacing / 2
        let reference = itemFrames[min(index, itemFrames.count - 1)]
        if edge == .bottom {
            let boundary = index < itemFrames.count
                ? itemFrames[index].minX - half
                : itemFrames[index - 1].maxX + half
            return CGRect(
                x: boundary - thickness / 2,
                y: reference.minY,
                width: thickness,
                height: reference.height
            )
        }
        let boundary = index < itemFrames.count
            ? itemFrames[index].minY - half
            : itemFrames[index - 1].maxY + half
        return CGRect(
            x: reference.minX,
            y: boundary - thickness / 2,
            width: reference.width,
            height: thickness
        )
    }
}
