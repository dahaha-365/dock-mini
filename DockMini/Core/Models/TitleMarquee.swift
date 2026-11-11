import CoreGraphics
import Foundation

enum TitleMarquee {
    static let gap: CGFloat = 24
    static let speed: Double = 30

    /// Distance the title has scrolled left at `elapsed` seconds, wrapping once per copy-plus-gap cycle.
    static func travel(elapsed: Double, textWidth: CGFloat, gap: CGFloat = gap, speed: Double = speed) -> CGFloat {
        let cycle = Double(textWidth + gap)
        guard cycle > 0 else { return 0 }
        let distance = elapsed * speed
        return CGFloat(distance.truncatingRemainder(dividingBy: cycle))
    }
}
