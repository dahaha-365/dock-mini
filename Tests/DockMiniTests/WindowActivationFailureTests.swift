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

    /// `NSRunningApplication.activate` returns false when macOS refuses to bring the application
    /// forward. That does not mean the process is gone, so the entry must not be marked unavailable.
    func testARefusedFrontRequestIsNotReportedAsProcessNotRunning() {
        XCTAssertNil(WindowActivationFrontPolicy.error(activateSucceeded: false, isProcessAlive: true))
        XCTAssertNil(WindowActivationFrontPolicy.error(activateSucceeded: true, isProcessAlive: true))
    }

    func testAProcessThatIsGoneIsReportedAsProcessNotRunning() {
        XCTAssertEqual(
            WindowActivationFrontPolicy.error(activateSucceeded: false, isProcessAlive: false),
            .processNotRunning
        )
        XCTAssertEqual(
            WindowActivationFrontPolicy.error(activateSucceeded: true, isProcessAlive: false),
            .processNotRunning
        )
    }

    func testAMissingWindowIsMarkedUnavailable() {
        XCTAssertTrue(WindowServiceError.windowNoLongerAvailable.marksPinnedWindowUnavailable)
        XCTAssertTrue(WindowServiceError.processNotRunning.marksPinnedWindowUnavailable)
        XCTAssertTrue(WindowServiceError.accessibilityDenied.marksPinnedWindowUnavailable)
    }

    /// The Accessibility title of a window can carry a suffix that the CoreGraphics title does not
    /// have, for example "Activity Monitor – All Processes". The window still has to be found, or
    /// the activation of a pinned window fails with "the app exposes only its current window".
    func testWindowIsFoundWhenTheAccessibilityTitleCarriesASuffix() {
        let candidate = WindowCandidate(
            windowID: 70,
            processIdentifier: 700,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: "活动监视器",
            ownerName: "Activity Monitor",
            bounds: CGRect(x: 491, y: 365, width: 1143, height: 640)
        )
        let other = WindowCandidate(
            windowID: 71,
            processIdentifier: 700,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: "其他窗口",
            ownerName: "Activity Monitor",
            bounds: candidate.bounds
        )

        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 700,
            bounds: candidate.bounds,
            title: "活动监视器 – 所有进程",
            among: [candidate, other]
        ), candidate)
    }

    /// A title that matches several windows stays ambiguous: no window is guessed.
    func testAmbiguousTitleIsNotGuessed() {
        let candidate = WindowCandidate(
            windowID: 72,
            processIdentifier: 700,
            bundleIdentifier: "com.example.app",
            title: "Report",
            ownerName: "Example",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        )
        let other = WindowCandidate(
            windowID: 73,
            processIdentifier: 700,
            bundleIdentifier: "com.example.app",
            title: "Report – Copy",
            ownerName: "Example",
            bounds: candidate.bounds
        )

        XCTAssertNil(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 700,
            bounds: candidate.bounds,
            title: "Report",
            among: [candidate, other]
        ))
    }

    /// An application can recreate its window, which gives the window a new identity. The entry has
    /// to find the window again, so that the user does not have to choose it once more.
    func testARecreatedWindowIsBoundAgain() {
        let pinned = PinnedWindow(candidate: WindowCandidate(
            windowID: 80,
            processIdentifier: 800,
            bundleIdentifier: "com.example.app",
            title: "Report",
            ownerName: "Example",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        ))
        // The application reopened the window, so it has a new identity.
        let recreated = WindowCandidate(
            windowID: 81,
            processIdentifier: 800,
            bundleIdentifier: "com.example.app",
            title: "Report",
            ownerName: "Example",
            bounds: CGRect(x: 40, y: 60, width: 320, height: 240)
        )
        let other = WindowCandidate(
            windowID: 82,
            processIdentifier: 800,
            bundleIdentifier: "com.example.app",
            title: "Log",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 100, height: 100)
        )

        XCTAssertEqual(
            WindowCandidateResolver.reboundCandidate(for: pinned, among: [recreated, other]),
            recreated
        )
    }

    /// A window of another application must never be bound to the entry.
    func testAWindowOfAnotherApplicationIsNotBound() {
        let pinned = PinnedWindow(candidate: WindowCandidate(
            windowID: 83,
            processIdentifier: 801,
            bundleIdentifier: "com.example.app",
            title: "Report",
            ownerName: "Example",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        ))
        let otherApp = WindowCandidate(
            windowID: 84,
            processIdentifier: 802,
            bundleIdentifier: "com.other.app",
            title: "Report",
            ownerName: "Other",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        )

        XCTAssertNil(WindowCandidateResolver.reboundCandidate(for: pinned, among: [otherApp]))
    }
}
