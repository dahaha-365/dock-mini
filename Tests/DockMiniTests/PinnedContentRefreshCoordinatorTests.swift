import XCTest
@testable import DockMini

@MainActor
final class PinnedContentRefreshCoordinatorTests: XCTestCase {
    /// A controllable clock so the minimum-interval policy can be exercised without real waiting.
    private final class Clock {
        var instant = Date(timeIntervalSince1970: 1_000)
        func now() -> Date { instant }
        func advance(_ seconds: TimeInterval) {
            instant = instant.addingTimeInterval(seconds)
        }
    }

    func testFirstRefreshRunsThePassAndCallsCompletion() {
        let clock = Clock()
        let ran = expectation(description: "pass ran")
        var passCount = 0
        let coordinator = PinnedContentRefreshCoordinator(now: clock.now) {
            passCount += 1
            ran.fulfill()
            return false
        }
        let completed = expectation(description: "completion called")
        coordinator.refresh { completed.fulfill() }
        wait(for: [ran, completed], timeout: 2)
        XCTAssertEqual(passCount, 1)
    }

    func testRefreshWithinMinimumIntervalIsSkippedUntilMarkedStale() {
        let clock = Clock()
        var passCount = 0
        let coordinator = PinnedContentRefreshCoordinator(now: clock.now) {
            passCount += 1
            return false
        }
        let first = expectation(description: "first pass")
        coordinator.refresh { first.fulfill() }
        wait(for: [first], timeout: 2)
        XCTAssertEqual(passCount, 1)

        // Content is fresh and the clock has not advanced past the minimum interval.
        let skippedCompletion = expectation(description: "skipped completion invoked immediately")
        coordinator.refresh { skippedCompletion.fulfill() }
        wait(for: [skippedCompletion], timeout: 2)
        XCTAssertEqual(passCount, 1)

        // Marking stale forces a pass even inside the interval.
        clock.advance(0.1)
        coordinator.markStale()
        let forced = expectation(description: "forced pass")
        coordinator.refresh { forced.fulfill() }
        wait(for: [forced], timeout: 2)
        XCTAssertEqual(passCount, 2)
    }

    func testForceBypassesThrottle() {
        let clock = Clock()
        var passCount = 0
        let coordinator = PinnedContentRefreshCoordinator(now: clock.now) {
            passCount += 1
            return false
        }
        let first = expectation(description: "first pass")
        coordinator.refresh { first.fulfill() }
        wait(for: [first], timeout: 2)

        let forced = expectation(description: "forced pass")
        coordinator.refresh(force: true) { forced.fulfill() }
        wait(for: [forced], timeout: 2)
        XCTAssertEqual(passCount, 2)
    }

    func testCadenceLifecycle() {
        let clock = Clock()
        let coordinator = PinnedContentRefreshCoordinator(
            cadenceInterval: .milliseconds(50),
            now: clock.now
        ) { false }
        XCTAssertFalse(coordinator.testHasCadence)
        coordinator.startCadence()
        XCTAssertTrue(coordinator.testHasCadence)
        // Starting again must not stack a second task.
        coordinator.startCadence()
        XCTAssertTrue(coordinator.testHasCadence)
        coordinator.stopCadence()
        XCTAssertFalse(coordinator.testHasCadence)
        coordinator.shutdown()
        XCTAssertFalse(coordinator.testHasCadence)
    }

    func testPassReturningStaleKeepsContentMarkedStale() {
        let clock = Clock()
        let coordinator = PinnedContentRefreshCoordinator(now: clock.now) { true }
        XCTAssertTrue(coordinator.testIsStale)
        let done = expectation(description: "pass finished")
        coordinator.refresh { done.fulfill() }
        wait(for: [done], timeout: 2)
        // The pass reported an unresolved entry, so the coordinator must keep asking on the next request.
        XCTAssertTrue(coordinator.testIsStale)
    }
}
