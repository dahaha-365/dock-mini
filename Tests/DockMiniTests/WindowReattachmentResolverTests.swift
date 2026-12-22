import CoreGraphics
import XCTest
@testable import DockMini

final class WindowReattachmentResolverTests: XCTestCase {
    private let saved = PersistedPinnedWindow(
        id: UUID(),
        bundleIdentifier: "com.example.app",
        displayLabel: "App",
        createdAt: .now
    )

    private func window(_ id: UInt32, width: CGFloat, height: CGFloat, onScreen: Bool) -> WindowCandidate {
        WindowCandidate(
            windowID: id,
            processIdentifier: 42,
            bundleIdentifier: "com.example.app",
            title: nil,
            ownerName: "App",
            bounds: CGRect(x: 0, y: 0, width: width, height: height),
            isOnScreen: onScreen
        )
    }

    func testSmallHelperWindowsAreNotCountedAsChoices() {
        let candidates = [
            window(1, width: 800, height: 600, onScreen: true),
            window(2, width: 40, height: 22, onScreen: true),
        ]

        XCTAssertEqual(WindowReattachmentResolver.candidates(for: saved, among: candidates).map(\.windowID), [1])
    }

    func testForegroundWindowsAreListedFirst() {
        let candidates = [
            window(1, width: 800, height: 600, onScreen: false),
            window(2, width: 800, height: 600, onScreen: true),
        ]

        XCTAssertEqual(WindowReattachmentResolver.candidates(for: saved, among: candidates).map(\.windowID), [2, 1])
    }

    func testExplicitReattachmentKeepsDistinctWindowsWithIdenticalBounds() {
        let candidates = [
            window(11, width: 800, height: 600, onScreen: true),
            window(12, width: 800, height: 600, onScreen: true),
            window(13, width: 800, height: 600, onScreen: false),
        ]

        let choices = WindowReattachmentResolver.candidates(
            forBundleIdentifier: saved.bundleIdentifier,
            among: candidates
        )

        XCTAssertEqual(choices.map(\.windowID), [11, 12, 13])
    }

    func testAXWindowMultiplicityKeepsSameBoundsWindowsSeparate() {
        let bounds = CGRect(x: 20, y: 30, width: 800, height: 600)
        let candidates = [
            WindowCandidate(windowID: 11, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "One", ownerName: "App", bounds: bounds, isOnScreen: true),
            WindowCandidate(windowID: 12, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "Two", ownerName: "App", bounds: bounds, isOnScreen: true),
            WindowCandidate(windowID: 13, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "Three", ownerName: "App", bounds: bounds, isOnScreen: false),
        ]

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [bounds, bounds, bounds],
            among: candidates
        )

        XCTAssertEqual(choices.map(\.windowID), [11, 12, 13])
    }

    func testOneAXWindowExcludesUnmatchedLargeHelperWindow() {
        let standardBounds = CGRect(x: 20, y: 30, width: 800, height: 600)
        let standard = WindowCandidate(windowID: 21, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "Folder", ownerName: "App", bounds: standardBounds, isOnScreen: true)
        let helper = WindowCandidate(windowID: 22, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "Inspector", ownerName: "App", bounds: CGRect(x: 900, y: 30, width: 420, height: 500), isOnScreen: true)

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [standardBounds],
            among: [standard, helper]
        )

        XCTAssertEqual(choices.map(\.windowID), [21])
    }

    func testUnmatchedAXFramesChooseNearestRemainingWindows() {
        let axFrames = [
            CGRect(x: 20, y: 30, width: 800, height: 600),
            CGRect(x: 520, y: 30, width: 800, height: 600),
        ]
        let first = WindowCandidate(windowID: 31, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "First", ownerName: "App", bounds: CGRect(x: 26, y: 34, width: 808, height: 604), isOnScreen: true)
        let second = WindowCandidate(windowID: 32, processIdentifier: 42, bundleIdentifier: saved.bundleIdentifier, title: "Second", ownerName: "App", bounds: CGRect(x: 526, y: 34, width: 808, height: 604), isOnScreen: true)

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: axFrames,
            among: [first, second]
        )

        XCTAssertEqual(choices.map(\.windowID), [31, 32])
    }

    func testUnmatchedAXFrameDoesNotStealAWindowMatchingALaterFrame() {
        // The first Accessibility frame matches no candidate. The old greedy fallback assigned the
        // nearest remaining window to it, leaving the second frame — which genuinely matches — with
        // nothing. The unmatched frame must be skipped and the real match preserved.
        let unmatchedFrame = CGRect(x: 5000, y: 5000, width: 300, height: 300)
        let realFrame = CGRect(x: 20, y: 30, width: 800, height: 600)
        let realWindow = WindowCandidate(
            windowID: 41,
            processIdentifier: 42,
            bundleIdentifier: saved.bundleIdentifier,
            title: "Real",
            ownerName: "App",
            bounds: realFrame,
            isOnScreen: true
        )

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [unmatchedFrame, realFrame],
            among: [realWindow]
        )

        XCTAssertEqual(choices.map(\.windowID), [41])
    }

    func testOtherAppsAreIgnored() {
        var other = window(3, width: 800, height: 600, onScreen: true)
        other = WindowCandidate(
            windowID: other.windowID,
            processIdentifier: other.processIdentifier,
            bundleIdentifier: "com.example.other",
            title: nil,
            ownerName: nil,
            bounds: other.bounds,
            isOnScreen: true
        )

        XCTAssertTrue(WindowReattachmentResolver.candidates(for: saved, among: [other]).isEmpty)
    }

    func testOnlyAccessibilityStandardWindowsAreChoices() {
        let xcodeMain = window(1, width: 900, height: 700, onScreen: true)
        let xcodeHelper = WindowCandidate(windowID: 2, processIdentifier: 42, bundleIdentifier: "com.apple.dt.Xcode", title: nil, ownerName: "Xcode", bounds: CGRect(x: 0, y: 0, width: 800, height: 600), isOnScreen: true)
        let frames = [xcodeMain.bounds]

        let choices = WindowReattachmentResolver.standardWindowCandidates(matching: frames, among: [xcodeMain, xcodeHelper])

        XCTAssertEqual(choices.map(\.windowID), [1])
    }

    func testUntitledCoreGraphicsWindowMatchesByAccessibilityFrame() {
        let chrome = WindowCandidate(windowID: 77, processIdentifier: 9, bundleIdentifier: "com.google.Chrome", title: nil, ownerName: "Google Chrome", bounds: CGRect(x: 0, y: 31, width: 1920, height: 1049), isOnScreen: true)

        let match = WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 9,
            bounds: CGRect(x: 0, y: 31, width: 1920, height: 1049),
            title: "Inbox - Google Chrome",
            among: [chrome]
        )

        XCTAssertEqual(match?.windowID, 77)
    }

    // MARK: Stage Manager

    /// Under Stage Manager the window server reports the strip thumbnail's frame while Accessibility
    /// still reports the real window. The thumbnail belongs to that Accessibility window.
    func testStageManagerThumbnailMatchesItsAccessibilityWindow() {
        let thumbnail = WindowCandidate(
            windowID: 95,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Spotify Free",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 626, width: 145, height: 154),
            isOnScreen: true
        )
        let realWindow = AccessibilityWindowFrame(
            title: "Spotify Free",
            frame: CGRect(x: 238, y: 51, width: 1488, height: 1004)
        )

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [realWindow],
            among: [thumbnail]
        )

        XCTAssertEqual(choices.map(\.windowID), [95])
    }

    /// The Stage Manager strip shrinks thumbnails below the minimum size of a real window. A
    /// thumbnail of an Accessibility standard window is still that window.
    func testStageManagerThumbnailBelowTheMinimumWindowSideStillMatches() {
        let thumbnail = WindowCandidate(
            windowID: 96,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Spotify Free",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 626, width: 80, height: 90),
            isOnScreen: true
        )
        let realWindow = AccessibilityWindowFrame(
            title: "Spotify Free",
            frame: CGRect(x: 238, y: 51, width: 1488, height: 1004)
        )

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [realWindow],
            among: [thumbnail]
        )

        XCTAssertEqual(choices.map(\.windowID), [96])
    }

    func testScaledDownWindowWithAnotherTitleIsNotAStageManagerThumbnail() {
        let other = WindowCandidate(
            windowID: 97,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Music",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 626, width: 145, height: 154),
            isOnScreen: true
        )
        let realWindow = AccessibilityWindowFrame(
            title: "Spotify Free",
            frame: CGRect(x: 238, y: 51, width: 1488, height: 1004)
        )

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [realWindow],
            among: [other]
        )

        XCTAssertTrue(choices.isEmpty)
    }

    func testSeveralScaledDownWindowsWithTheSameTitleAreNotGuessed() {
        let first = WindowCandidate(
            windowID: 98,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Spotify Free",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 626, width: 145, height: 154),
            isOnScreen: true
        )
        let second = WindowCandidate(
            windowID: 99,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Spotify Free",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 400, width: 145, height: 154),
            isOnScreen: true
        )
        let realWindow = AccessibilityWindowFrame(
            title: "Spotify Free",
            frame: CGRect(x: 238, y: 51, width: 1488, height: 1004)
        )

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: [realWindow],
            among: [first, second]
        )

        XCTAssertTrue(choices.isEmpty)
    }

    func testARealWindowAndAStageManagerThumbnailAreBothChoices() {
        let real = WindowCandidate(
            windowID: 51,
            processIdentifier: 42,
            bundleIdentifier: saved.bundleIdentifier,
            title: "Doc A",
            ownerName: "App",
            bounds: CGRect(x: 20, y: 30, width: 800, height: 600),
            isOnScreen: true
        )
        let thumbnail = WindowCandidate(
            windowID: 52,
            processIdentifier: 42,
            bundleIdentifier: saved.bundleIdentifier,
            title: "Doc B",
            ownerName: "App",
            bounds: CGRect(x: 15, y: 626, width: 160, height: 120),
            isOnScreen: true
        )
        let helper = WindowCandidate(
            windowID: 53,
            processIdentifier: 42,
            bundleIdentifier: saved.bundleIdentifier,
            title: "Inspector",
            ownerName: "App",
            bounds: CGRect(x: 900, y: 30, width: 420, height: 500),
            isOnScreen: true
        )
        let windows = [
            AccessibilityWindowFrame(title: "Doc A", frame: real.bounds),
            AccessibilityWindowFrame(title: "Doc B", frame: CGRect(x: 500, y: 100, width: 1200, height: 900)),
        ]

        let choices = WindowReattachmentResolver.standardWindowCandidates(
            matching: windows,
            among: [real, thumbnail, helper]
        )

        XCTAssertEqual(choices.map(\.windowID), [51, 52])
    }

    // MARK: Reattachment candidates

    /// Activity Monitor can report no Accessibility standard windows while CoreGraphics still lists
    /// stale real-sized surfaces off screen. Those cannot be raised when clicked, so they must not
    /// be offered for reattachment.
    func testNoReattachmentChoicesWhenTheAppReportsNoStandardWindow() {
        let staleHelper = WindowCandidate(
            windowID: 942,
            processIdentifier: 796,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: nil,
            ownerName: "活动监视器",
            bounds: CGRect(x: 0, y: 580, width: 500, height: 500),
            isOnScreen: false
        )
        let staleMain = WindowCandidate(
            windowID: 94,
            processIdentifier: 796,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: "活动监视器",
            ownerName: "活动监视器",
            bounds: CGRect(x: 895, y: 181, width: 1143, height: 758),
            isOnScreen: false
        )

        let choices = WindowReattachmentResolver.reattachmentCandidates(
            among: [staleHelper, staleMain],
            accessibilityWindows: []
        )

        XCTAssertTrue(choices.isEmpty)
    }

    func testReattachmentCandidatesFallBackToRealWindowsWithoutAccessibility() {
        let helper = window(1, width: 500, height: 500, onScreen: false)
        let main = window(2, width: 1143, height: 758, onScreen: true)

        let choices = WindowReattachmentResolver.reattachmentCandidates(
            among: [helper, main],
            accessibilityWindows: nil
        )

        XCTAssertEqual(choices.map(\.windowID), [2, 1])
    }

    func testReattachmentCandidatesOfferOnlyTheAccessibilityStandardWindow() {
        let helper = WindowCandidate(
            windowID: 942,
            processIdentifier: 796,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: nil,
            ownerName: "活动监视器",
            bounds: CGRect(x: 0, y: 580, width: 500, height: 500),
            isOnScreen: false
        )
        let main = WindowCandidate(
            windowID: 94,
            processIdentifier: 796,
            bundleIdentifier: "com.apple.ActivityMonitor",
            title: "活动监视器",
            ownerName: "活动监视器",
            bounds: CGRect(x: 895, y: 181, width: 1143, height: 758),
            isOnScreen: false
        )
        let standard = AccessibilityWindowFrame(
            title: "活动监视器 – 所有进程",
            frame: main.bounds
        )

        let choices = WindowReattachmentResolver.reattachmentCandidates(
            among: [helper, main],
            accessibilityWindows: [standard]
        )

        XCTAssertEqual(choices.map(\.windowID), [94])
    }

    func testReattachmentCandidatesIncludeAStageManagerThumbnail() {
        let thumbnail = WindowCandidate(
            windowID: 95,
            processIdentifier: 798,
            bundleIdentifier: "com.spotify.client",
            title: "Spotify Free",
            ownerName: "Spotify",
            bounds: CGRect(x: 15, y: 626, width: 145, height: 154),
            isOnScreen: true
        )
        let standard = AccessibilityWindowFrame(
            title: "Spotify Free",
            frame: CGRect(x: 238, y: 51, width: 1488, height: 1004)
        )

        let choices = WindowReattachmentResolver.reattachmentCandidates(
            among: [thumbnail],
            accessibilityWindows: [standard]
        )

        XCTAssertEqual(choices.map(\.windowID), [95])
    }
}

final class WindowReattachmentSpaceTests: XCTestCase {
    func testOnScreenWindowWinsOverOffSpaceWindowsWithTheSameFrame() {
        let frame = CGRect(x: 456, y: 254, width: 1433, height: 1024)
        let offSpaceA = WindowCandidate(windowID: 40635, processIdentifier: 1, bundleIdentifier: "com.apple.finder", title: "subscribes", ownerName: "Finder", bounds: frame, isOnScreen: false)
        let offSpaceB = WindowCandidate(windowID: 33538, processIdentifier: 1, bundleIdentifier: "com.apple.finder", title: "debug", ownerName: "Finder", bounds: frame, isOnScreen: false)
        let onScreen = WindowCandidate(windowID: 50, processIdentifier: 1, bundleIdentifier: "com.apple.finder", title: "dist", ownerName: "Finder", bounds: frame, isOnScreen: true)

        let choices = WindowReattachmentResolver.standardWindowCandidates(matching: [frame], among: [offSpaceA, offSpaceB, onScreen])

        XCTAssertEqual(choices.map(\.windowID), [50])
    }
}
