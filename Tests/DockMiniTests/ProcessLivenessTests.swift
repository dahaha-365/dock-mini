import XCTest
@testable import DockMini

final class ProcessLivenessTests: XCTestCase {
    func testTheCurrentProcessIsAlive() {
        XCTAssertTrue(ProcessLiveness.isAlive(ProcessInfo.processInfo.processIdentifier))
    }

    func testAProcessThatExitedIsNotAlive() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/true")
        try process.run()
        let processIdentifier = process.processIdentifier
        process.waitUntilExit()

        XCTAssertFalse(ProcessLiveness.isAlive(processIdentifier))
    }

    /// `kill` treats 0 and negative identifiers as process groups, so they never mean one process.
    /// An entry without a runtime identity passes -1, which must not be reported as a running app.
    func testGroupIdentifiersAreNotTreatedAsProcesses() {
        XCTAssertFalse(ProcessLiveness.isAlive(0))
        XCTAssertFalse(ProcessLiveness.isAlive(-1))
    }
}
