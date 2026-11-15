import XCTest
@testable import DockMini

final class CostBoundedCacheTests: XCTestCase {
    func testEvictsLeastRecentlyUsedValuesToStayWithinCostLimit() {
        var cache = CostBoundedCache<String, String>(maximumCost: 6, costOfValue: \.count)
        cache.insert("aa", for: "first")
        cache.insert("bb", for: "second")
        XCTAssertEqual(cache.value(for: "first"), "aa")

        cache.insert("ccc", for: "third")

        XCTAssertEqual(cache.value(for: "first"), "aa")
        XCTAssertNil(cache.value(for: "second"))
        XCTAssertEqual(cache.value(for: "third"), "ccc")
        XCTAssertEqual(cache.totalCost, 5)
        XCTAssertEqual(cache.count, 2)
    }

    func testReplacingAndRemovingValuesUpdatesTrackedCost() {
        var cache = CostBoundedCache<String, String>(maximumCost: 10, costOfValue: \.count)
        cache.insert("abc", for: "item")
        cache.insert("xy", for: "item")
        XCTAssertEqual(cache.totalCost, 2)

        cache.removeValue(for: "item")

        XCTAssertEqual(cache.totalCost, 0)
        XCTAssertEqual(cache.count, 0)
    }

    func testValueLargerThanBudgetIsNotRetained() {
        var cache = CostBoundedCache<String, String>(maximumCost: 3, costOfValue: \.count)
        cache.insert("oversized", for: "item")

        XCTAssertNil(cache.value(for: "item"))
        XCTAssertEqual(cache.totalCost, 0)
    }

    func testCacheClearsAllValuesAndCost() {
        var cache = CostBoundedCache<String, String>(maximumCost: 10, costOfValue: \.count)
        cache.insert("one", for: "first")
        cache.insert("two", for: "second")

        cache.removeAll()

        XCTAssertNil(cache.value(for: "first"))
        XCTAssertNil(cache.value(for: "second"))
        XCTAssertEqual(cache.totalCost, 0)
    }

    func testRetainAllRemovesStaleKeys() {
        var cache = CostBoundedCache<String, String>(maximumCost: 10, costOfValue: \.count)
        cache.insert("one", for: "first")
        cache.insert("two", for: "second")

        cache.retainAll(keys: ["second"])

        XCTAssertNil(cache.value(for: "first"))
        XCTAssertEqual(cache.value(for: "second"), "two")
        XCTAssertEqual(cache.totalCost, 3)
    }
}
