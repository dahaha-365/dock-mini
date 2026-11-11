import XCTest
@testable import DockMini

final class PinnedWindowPresenceTests: XCTestCase {
    func testTerminatedProcessRemovesImmediately() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: false, windowPresent: false, consecutiveMisses: 0),
            .remove
        )
    }

    func testPresentWindowKeepsItAndResetsMisses() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: true, consecutiveMisses: 1),
            .keep(consecutiveMisses: 0)
        )
    }

    func testSingleMissIsTolerated() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: false, consecutiveMisses: 0),
            .keep(consecutiveMisses: 1)
        )
    }

    func testConsecutiveMissesRemoveTheItem() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: false, consecutiveMisses: 1),
            .remove
        )
    }
}
