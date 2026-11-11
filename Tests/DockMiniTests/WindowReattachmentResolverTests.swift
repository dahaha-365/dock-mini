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
