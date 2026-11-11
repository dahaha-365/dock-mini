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
}
