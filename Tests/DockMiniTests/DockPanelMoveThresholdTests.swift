import XCTest
@testable import DockMini

final class DockPanelMoveThresholdTests: XCTestCase {
    func testMovementDoesNotStartBeforeActivationDelay() {
        XCTAssertFalse(DockPanelMoveThreshold.hasElapsed(since: 10, at: 10.149))
    }

    func testMovementStartsAtActivationDelay() {
        XCTAssertTrue(DockPanelMoveThreshold.hasElapsed(since: 10, at: 10.15))
    }

    func testEarlierEventTimeDoesNotStartMovement() {
        XCTAssertFalse(DockPanelMoveThreshold.hasElapsed(since: 10, at: 9.99))
    }
}
