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

    func testAccessibilityFrameSelectsTheDraggedWindowOverAnOverlay() {
        let main = WindowCandidate(windowID: 10, processIdentifier: 7, bundleIdentifier: "com.google.Chrome", title: nil, ownerName: "Chrome", bounds: CGRect(x: 100, y: 100, width: 900, height: 700), isOnScreen: true)
        let overlay = WindowCandidate(windowID: 11, processIdentifier: 7, bundleIdentifier: "com.google.Chrome", title: nil, ownerName: "Chrome", bounds: CGRect(x: 100, y: 100, width: 900, height: 60), isOnScreen: true)

        let match = WindowCandidateResolver.candidate(
            matchingAccessibilityBounds: main.bounds,
            at: CGPoint(x: 300, y: 120),
            among: [overlay, main]
        )

        XCTAssertEqual(match?.windowID, 10)
    }

    func testOnlyAccessibilityStandardWindowsAreChoices() {
        let xcodeMain = window(1, width: 900, height: 700, onScreen: true)
        let xcodeHelper = WindowCandidate(windowID: 2, processIdentifier: 42, bundleIdentifier: "com.apple.dt.Xcode", title: nil, ownerName: "Xcode", bounds: CGRect(x: 0, y: 0, width: 800, height: 600), isOnScreen: true)
        let frames = [xcodeMain.bounds]

        let choices = WindowReattachmentResolver.standardWindowCandidates(matching: frames, among: [xcodeMain, xcodeHelper])

        XCTAssertEqual(choices.map(\.windowID), [1])
    }
}
