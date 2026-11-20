import XCTest
@testable import DockMini

final class PinnedWindowOrderTests: XCTestCase {
    /// A saved entry that carries an identity another entry already uses is dropped: two items with
    /// the same identity would share their hover state, so the action of one would appear on both.
    func testDuplicateIdentitiesAreDroppedWhenEntriesAreRestored() {
        let first = PersistedPinnedWindow(
            id: UUID(),
            bundleIdentifier: "com.apple.finder",
            displayLabel: "访达",
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let duplicate = PersistedPinnedWindow(
            id: first.id,
            bundleIdentifier: "com.apple.finder",
            displayLabel: "访达",
            createdAt: Date(timeIntervalSince1970: 200)
        )
        let other = PersistedPinnedWindow(
            id: UUID(),
            bundleIdentifier: "com.apple.terminal",
            displayLabel: "终端",
            createdAt: Date(timeIntervalSince1970: 300)
        )

        let restored = PinnedWindowOrder.restored([first, duplicate, other])

        XCTAssertEqual(restored.count, 2)
        XCTAssertEqual(restored.map(\.id), [first.id, other.id])
    }

    /// Entries with their own identity are all restored.
    func testEntriesWithDistinctIdentitiesAreRestored() {
        let items = (0..<3).map { index in
            PersistedPinnedWindow(
                id: UUID(),
                bundleIdentifier: "com.example.app",
                displayLabel: "Window \(index)",
                createdAt: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }

        let restored = PinnedWindowOrder.restored(items)

        XCTAssertEqual(restored.count, 3)
        XCTAssertEqual(Set(restored.map(\.id)).count, 3)
    }
}
