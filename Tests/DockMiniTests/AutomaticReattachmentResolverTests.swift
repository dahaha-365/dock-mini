import CoreGraphics
import XCTest
@testable import DockMini

final class AutomaticReattachmentResolverTests: XCTestCase {
    private func window(
        _ id: UInt32,
        title: String?,
        onScreen: Bool = true,
        bundleIdentifier: String = "com.example.app"
    ) -> WindowCandidate {
        WindowCandidate(
            windowID: id,
            processIdentifier: 42,
            bundleIdentifier: bundleIdentifier,
            title: title,
            ownerName: "App",
            bounds: CGRect(x: 0, y: 0, width: 800, height: 600),
            isOnScreen: onScreen
        )
    }

    func testWindowThatKeepsTheTitleIsBound() {
        let titled = window(1, title: "Cherry Studio")
        let other = window(2, title: "Cherry Studio - Tab", onScreen: false)

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: "Cherry Studio",
            appWindows: [titled, other],
            eligible: [titled, other]
        )

        XCTAssertEqual(candidate?.windowID, 1)
    }

    func testChangedTitleIsBoundWhenOnlyOneWindowContainsIt() {
        let renamed = window(3, title: "Notes 2")

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: "Notes",
            appWindows: [renamed],
            eligible: [renamed]
        )

        XCTAssertEqual(candidate?.windowID, 3)
    }

    func testOnlyVisibleWindowIsBoundWhenTheApplicationKeepsHiddenWindows() {
        let visible = window(4, title: nil)
        let hidden = window(5, title: nil, onScreen: false)

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: nil,
            appWindows: [visible, hidden],
            eligible: [visible, hidden]
        )

        XCTAssertEqual(candidate?.windowID, 4)
    }

    func testSeveralVisibleWindowsStayAmbiguous() {
        let first = window(6, title: nil)
        let second = window(7, title: nil)

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: nil,
            appWindows: [first, second],
            eligible: [first, second]
        )

        XCTAssertNil(candidate)
    }

    func testSeveralWindowsWithTheSameTitleStayAmbiguous() {
        let first = window(8, title: "Report")
        let second = window(9, title: "Report")

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: "Report",
            appWindows: [first, second],
            eligible: [first, second]
        )

        XCTAssertNil(candidate)
    }

    func testSingleWindowOnAnotherSpaceIsBound() {
        let hidden = window(10, title: nil, onScreen: false)

        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: nil,
            appWindows: [hidden],
            eligible: [hidden]
        )

        XCTAssertEqual(candidate?.windowID, 10)
    }

    func testNoWindowStaysUnbound() {
        let candidate = AutomaticReattachmentResolver.automaticCandidate(
            title: "Cherry Studio",
            appWindows: [],
            eligible: []
        )

        XCTAssertNil(candidate)
    }
}

final class PinnedWindowReattachTests: XCTestCase {
    func testEntriesWithoutAWindowWaitForOne() {
        XCTAssertTrue(PinnedWindowAvailability.needsReattachment.needsWindowBinding)
        XCTAssertTrue(PinnedWindowAvailability.ownerTerminated.needsWindowBinding)
        XCTAssertFalse(PinnedWindowAvailability.available.needsWindowBinding)
        XCTAssertFalse(PinnedWindowAvailability.windowUnavailable.needsWindowBinding)
    }

    func testHiddenTitleKeepsTheLastKnownTitle() {
        var pinnedWindow = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: "Cherry Studio",
            ownerName: "App",
            bounds: CGRect(x: 0, y: 0, width: 800, height: 600),
            isOnScreen: true
        ))

        pinnedWindow.reattach(to: WindowCandidate(
            windowID: 2,
            processIdentifier: 43,
            bundleIdentifier: "com.example.app",
            title: nil,
            ownerName: "App",
            bounds: CGRect(x: 10, y: 20, width: 900, height: 700),
            isOnScreen: true
        ))

        XCTAssertEqual(pinnedWindow.title, "Cherry Studio")
        XCTAssertEqual(pinnedWindow.runtimeWindowID, 2)
        XCTAssertEqual(pinnedWindow.processIdentifier, 43)
        XCTAssertEqual(pinnedWindow.availability, .available)
    }
}
