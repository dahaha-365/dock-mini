import CoreGraphics
import XCTest
@testable import DockMini

final class WindowRestoreAnimationTests: XCTestCase {
    func testPositionsEndExactlyAtTargetWithRequestedFrameCount() {
        let start = CGPoint(x: 100, y: 400)
        let end = CGPoint(x: 300, y: 120)

        let positions = WindowRestoreAnimation.positions(from: start, to: end, frameCount: 15)

        XCTAssertEqual(positions.count, 15)
        XCTAssertEqual(positions.last, end)
    }

    func testPositionsEaseOutTowardTarget() {
        let start = CGPoint(x: 0, y: 0)
        let end = CGPoint(x: 100, y: 100)

        let positions = WindowRestoreAnimation.positions(from: start, to: end, frameCount: 10)

        let distances = positions.map { hypot($0.x - end.x, $0.y - end.y) }
        XCTAssertEqual(distances, distances.sorted(by: >))
        XCTAssertGreaterThan(positions[0].x, 100 / 10, "first frame should move faster than linear interpolation")
    }

    func testPositionsWithoutFramesJumpToTarget() {
        let end = CGPoint(x: 42, y: 24)

        XCTAssertEqual(WindowRestoreAnimation.positions(from: .zero, to: end, frameCount: 0), [end])
    }

    func testPositionsStayAtTargetWhenAlreadyAligned() {
        let target = CGPoint(x: 50, y: 60)

        let positions = WindowRestoreAnimation.positions(from: target, to: target, frameCount: 5)

        XCTAssertEqual(positions, Array(repeating: target, count: 5))
    }
}
