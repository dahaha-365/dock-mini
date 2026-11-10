import CoreGraphics
import Foundation

enum WindowRestoreAnimation {
    static let frameCount = 15
    static let frameDelay: Duration = .milliseconds(16)

    static func positions(from start: CGPoint, to end: CGPoint, frameCount: Int) -> [CGPoint] {
        guard frameCount > 0 else { return [end] }
        return (1...frameCount).map { index in
            guard index < frameCount else { return end }
            let remaining = 1 - CGFloat(index) / CGFloat(frameCount)
            let progress = 1 - remaining * remaining * remaining
            return CGPoint(
                x: start.x + (end.x - start.x) * progress,
                y: start.y + (end.y - start.y) * progress
            )
        }
    }
}
