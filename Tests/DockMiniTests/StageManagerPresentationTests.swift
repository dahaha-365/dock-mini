import CoreGraphics
import XCTest
@testable import DockMini

final class StageManagerPresentationTests: XCTestCase {
    private func window(_ title: String?, width: CGFloat, height: CGFloat) -> AccessibilityWindowFrame {
        AccessibilityWindowFrame(title: title, frame: CGRect(x: 0, y: 0, width: width, height: height))
    }

    /// A window in the Stage Manager strip is the real window scaled down: the window server reports
    /// the thumbnail's frame while Accessibility still reports the window.
    func testAStripThumbnailIsRecognised() {
        XCTAssertTrue(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 15, y: 779, width: 161, height: 181),
            windowTitle: "新标签页",
            accessibilityWindows: [window("新标签页 - Google Chrome", width: 1676, height: 1049)]
        ))
    }

    func testAWindowAtItsOwnFrameIsNotAThumbnail() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 266, y: 136, width: 1400, height: 900),
            windowTitle: "MiniMax Code",
            accessibilityWindows: [window("MiniMax Code", width: 1400, height: 900)]
        ))
    }

    func testASmallWindowIsNotAThumbnailWhenAccessibilityAgrees() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 100, y: 100, width: 240, height: 150),
            windowTitle: "Calculator",
            accessibilityWindows: [window("Calculator", width: 240, height: 150)]
        ))
    }

    /// A thumbnail shrinks the whole window. A window whose width alone disagrees with Accessibility
    /// is a transition or a reporting difference, not a thumbnail.
    func testASingleSideShrinkingIsNotAThumbnail() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 400, height: 1049),
            windowTitle: "Doc",
            accessibilityWindows: [window("Doc", width: 1676, height: 1049)]
        ))
    }

    func testAWindowWithoutATitleIsNotJudged() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 161, height: 181),
            windowTitle: nil,
            accessibilityWindows: [window("Whatever", width: 1676, height: 1049)]
        ))
    }

    func testAWindowWhoseTitleMatchesNoAccessibilityWindowIsNotJudged() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 161, height: 181),
            windowTitle: "Untitled helper",
            accessibilityWindows: [window("Main Window", width: 1676, height: 1049)]
        ))
    }

    /// Another Accessibility window of the same application that already sits at the reported frame
    /// proves the window server reports a real window, so the frame is not a thumbnail.
    func testAnyAccessibilityWindowAtTheReportedFrameClearsTheThumbnail() {
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 161, height: 181),
            windowTitle: "Notes",
            accessibilityWindows: [
                window("Notes", width: 161, height: 181),
                window("Notes", width: 1676, height: 1049)
            ]
        ))
    }

    func testTheScaleLimitSeparatesAThumbnailFromAResize() {
        let accessibility = [window("Doc", width: 1000, height: 1000)]
        XCTAssertTrue(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 750, height: 750),
            windowTitle: "Doc",
            accessibilityWindows: accessibility
        ))
        XCTAssertFalse(StageManagerPresentationResolver.isThumbnail(
            windowFrame: CGRect(x: 0, y: 0, width: 751, height: 751),
            windowTitle: "Doc",
            accessibilityWindows: accessibility
        ))
    }
}

final class StageManagerWindowResolutionTests: XCTestCase {
    private let realBounds = CGRect(x: 238, y: 51, width: 1488, height: 1004)

    private func thumbnail(
        id: UInt32,
        title: String?,
        bounds: CGRect = CGRect(x: 15, y: 626, width: 145, height: 154)
    ) -> WindowCandidate {
        WindowCandidate(
            windowID: id,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: title,
            ownerName: "Spotify",
            bounds: bounds,
            isOnScreen: true
        )
    }

    /// Clicking a pinned window resolves its Accessibility window back to the CoreGraphics window.
    /// Under Stage Manager that CoreGraphics window is the strip thumbnail.
    func testTheStageManagerThumbnailIsResolvedFromItsAccessibilityWindow() {
        let candidate = WindowCandidateResolver.addressableCandidate(
            processIdentifier: 798,
            bounds: realBounds,
            title: "Spotify Free",
            among: [thumbnail(id: 95, title: "Spotify Free")]
        )

        XCTAssertEqual(candidate?.windowID, 95)
    }

    /// CoreGraphics hides window titles without screen recording permission. A single scaled-down
    /// presentation of the Accessibility window is still unambiguous.
    func testSoleScaledDownWindowIsResolvedWhenTitlesAreHidden() {
        let candidate = WindowCandidateResolver.addressableCandidate(
            processIdentifier: 798,
            bounds: realBounds,
            title: nil,
            among: [thumbnail(id: 95, title: nil)]
        )

        XCTAssertEqual(candidate?.windowID, 95)
    }

    func testScaledDownWindowWithAnotherTitleIsNotTheAccessibilityWindow() {
        let candidate = WindowCandidateResolver.addressableCandidate(
            processIdentifier: 798,
            bounds: realBounds,
            title: "Spotify Free",
            among: [thumbnail(id: 95, title: "Music")]
        )

        XCTAssertNil(candidate)
    }

    func testSeveralScaledDownWindowsWithHiddenTitlesAreNotGuessed() {
        let candidates = [
            thumbnail(id: 95, title: nil),
            thumbnail(id: 96, title: nil, bounds: CGRect(x: 15, y: 400, width: 145, height: 154)),
        ]

        XCTAssertNil(WindowCandidateResolver.addressableCandidate(
            processIdentifier: 798,
            bounds: realBounds,
            title: nil,
            among: candidates
        ))
    }
}
