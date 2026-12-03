import XCTest
@testable import DockMini

final class EventTapAndTerminationPolicyTests: XCTestCase {
    // MARK: Event tap recovery

    func testDisabledTapIsReEnabledWhileInputMonitoringIsGranted() {
        XCTAssertEqual(
            EventTapRecoveryPolicy.decision(inputMonitoringAuthorized: true),
            .reenable
        )
    }

    func testDisabledTapReportsRevokedPermissionWhenNotAuthorized() {
        XCTAssertEqual(
            EventTapRecoveryPolicy.decision(inputMonitoringAuthorized: false),
            .permissionRevoked
        )
    }

    // MARK: Terminated preview policy

    func testStopsPreviewWhenActiveWindowOwnerTerminates() {
        var window = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 200, height: 200)
        ))
        let activeID = window.id
        window.availability = .available

        XCTAssertTrue(
            TerminatedPreviewPolicy.shouldStopPreview(
                terminatedProcessIdentifier: 42,
                entries: [window],
                activePreviewID: activeID
            )
        )
    }

    func testDoesNotStopPreviewWhenAnotherProcessTerminates() {
        let window = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 200, height: 200)
        ))

        XCTAssertFalse(
            TerminatedPreviewPolicy.shouldStopPreview(
                terminatedProcessIdentifier: 99,
                entries: [window],
                activePreviewID: window.id
            )
        )
    }

    func testDoesNotStopPreviewWhenNoPreviewIsActive() {
        let window = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 200, height: 200)
        ))

        XCTAssertFalse(
            TerminatedPreviewPolicy.shouldStopPreview(
                terminatedProcessIdentifier: 42,
                entries: [window],
                activePreviewID: nil
            )
        )
    }

    /// Regression test for the original bug: after the entries' process identifiers are cleared,
    /// the decision must not be evaluated against the cleared state. The policy takes the entries
    /// before clearing, and this documents that a nil process identifier never matches.
    func testClearedProcessIdentifierNeverMatches() {
        var window = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 200, height: 200)
        ))
        let activeID = window.id
        window.processIdentifier = nil

        XCTAssertFalse(
            TerminatedPreviewPolicy.shouldStopPreview(
                terminatedProcessIdentifier: 42,
                entries: [window],
                activePreviewID: activeID
            )
        )
    }
}
