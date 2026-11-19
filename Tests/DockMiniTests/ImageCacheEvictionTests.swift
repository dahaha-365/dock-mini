import XCTest
@testable import DockMini

final class ImageCacheEvictionTests: XCTestCase {
    /// The icon and symbol caches are bounded by decoded bytes and drop the least recently used
    /// entry, so a long session cannot keep every decoded image alive.
    func testLeastRecentlyUsedEntryIsDroppedWhenTheCostLimitIsReached() {
        var cache = CostBoundedCache<String, Int>(
            maximumCost: 10,
            costOfValue: { $0 }
        )
        cache.insert(4, for: "a")
        cache.insert(4, for: "b")
        XCTAssertEqual(cache.totalCost, 8)

        // "a" is used again, so "b" becomes the least recently used entry.
        XCTAssertEqual(cache.value(for: "a"), 4)
        cache.insert(4, for: "c")

        XCTAssertEqual(cache.totalCost, 8)
        XCTAssertNil(cache.value(for: "b"))
        XCTAssertEqual(cache.value(for: "a"), 4)
        XCTAssertEqual(cache.value(for: "c"), 4)
    }

    func testAnEntryLargerThanTheLimitIsNotCached() {
        var cache = CostBoundedCache<String, Int>(
            maximumCost: 10,
            costOfValue: { $0 }
        )
        cache.insert(11, for: "a")

        XCTAssertNil(cache.value(for: "a"))
        XCTAssertEqual(cache.totalCost, 0)
    }

    func testReusingAnEntryDoesNotChargeItTwice() {
        var cache = CostBoundedCache<String, Int>(
            maximumCost: 10,
            costOfValue: { $0 }
        )
        cache.insert(6, for: "a")
        _ = cache.value(for: "a")
        cache.insert(6, for: "a")

        XCTAssertEqual(cache.totalCost, 6)
        XCTAssertEqual(cache.count, 1)
    }
}
