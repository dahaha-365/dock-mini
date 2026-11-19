import XCTest
@testable import DockMini

final class WindowActivationFailureTests: XCTestCase {
    /// A window that still exists but cannot be raised right now must not be marked unavailable:
    /// that is the case for an inactive tab of a tabbed application, which comes back as soon as
    /// the application shows it again.
    func testWindowThatCannotBeRaisedStaysAvailable() {
        XCTAssertFalse(WindowServiceError.windowNotActivatable.marksPinnedWindowUnavailable)
        XCTAssertFalse(WindowServiceError.unsupportedWindow.marksPinnedWindowUnavailable)
        XCTAssertFalse(WindowServiceError.windowNotVisible.marksPinnedWindowUnavailable)
    }

    func testAMissingWindowIsMarkedUnavailable() {
        XCTAssertTrue(WindowServiceError.windowNoLongerAvailable.marksPinnedWindowUnavailable)
        XCTAssertTrue(WindowServiceError.processNotRunning.marksPinnedWindowUnavailable)
        XCTAssertTrue(WindowServiceError.accessibilityDenied.marksPinnedWindowUnavailable)
    }
}
