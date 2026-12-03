import XCTest
import ApplicationServices
@testable import DockMini

final class AXApplicationCacheTests: XCTestCase {
    func testRemoveDropsTheElement() {
        let cache = AXApplicationCache()
        // Use the current process so the liveness check accepts the cached element.
        let ownPID = Int32(ProcessInfo.processInfo.processIdentifier)

        let first = cache.application(for: ownPID)
        let second = cache.application(for: ownPID)
        XCTAssertTrue(first as AnyObject === second as AnyObject,
                      "A live process reuses its cached Accessibility element")
        XCTAssertEqual(cache.retainedEntryCount, 1)

        cache.remove(processIdentifier: ownPID)
        XCTAssertEqual(cache.retainedEntryCount, 0)
    }

    func testDeadProcessIdentifierDoesNotReuseAStaleElement() {
        let cache = AXApplicationCache()
        // A PID that does not map to a running process fails the liveness check, so even if a value
        // were present it must be rebuilt rather than handing back a stale, possibly recycled element.
        let deadPID: Int32 = 999_999

        let first = cache.application(for: deadPID)
        let second = cache.application(for: deadPID)
        // AXUIElement equality follows the underlying CF object (same pid), so compare identities:
        // a dead PID must produce a fresh element rather than reuse the cached one.
        XCTAssertFalse(first as AnyObject === second as AnyObject,
                       "A non-live PID must not be served a cached element")
        // Each lookup replaces rather than accumulates, so the cache stays bounded for dead PIDs too.
        XCTAssertEqual(cache.retainedEntryCount, 1)
    }
}
