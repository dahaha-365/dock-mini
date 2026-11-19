import XCTest
@testable import DockMini

final class PinnedContentRefreshPolicyTests: XCTestCase {
    func testRefreshRunsWhenContentWasNeverRefreshed() {
        XCTAssertTrue(PinnedContentRefreshPolicy.shouldRefresh(
            isStale: false,
            lastRefresh: nil,
            now: Date()
        ))
    }

    func testStaleContentRefreshesImmediately() {
        let now = Date()
        XCTAssertTrue(PinnedContentRefreshPolicy.shouldRefresh(
            isStale: true,
            lastRefresh: now.addingTimeInterval(-0.1),
            now: now
        ))
    }

    func testRecentRefreshIsReusedWhenContentIsFresh() {
        let now = Date()
        XCTAssertFalse(PinnedContentRefreshPolicy.shouldRefresh(
            isStale: false,
            lastRefresh: now.addingTimeInterval(-0.2),
            now: now
        ))
    }

    func testOldRefreshIsRepeatedWhenContentIsFresh() {
        let now = Date()
        XCTAssertTrue(PinnedContentRefreshPolicy.shouldRefresh(
            isStale: false,
            lastRefresh: now.addingTimeInterval(-PinnedContentRefreshPolicy.minimumInterval - 0.1),
            now: now
        ))
    }
}

final class WindowRefreshSnapshotTests: XCTestCase {
    func testSnapshotMatchesPinnedWindowByRuntimeIdentity() {
        let candidate = WindowCandidate(
            windowID: 42,
            processIdentifier: 420,
            bundleIdentifier: "com.example.app",
            title: "Document",
            ownerName: "Example",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        )
        let snapshot = WindowRefreshSnapshot(allCandidates: [candidate])

        XCTAssertTrue(snapshot.contains(candidate))
        XCTAssertFalse(snapshot.contains(WindowCandidate(
            windowID: 43,
            processIdentifier: 420,
            bundleIdentifier: "com.example.app",
            title: "Document",
            ownerName: "Example",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        )))
    }

    func testSnapshotExposesReattachableWindowsPerApp() {
        let candidate = WindowCandidate(
            windowID: 7,
            processIdentifier: 70,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 400, height: 300)
        )
        var snapshot = WindowRefreshSnapshot(allCandidates: [candidate])
        snapshot.reattachableByBundleIdentifier["com.example.app"] = [candidate]

        XCTAssertEqual(snapshot.reattachableCandidates(for: "com.example.app").count, 1)
        XCTAssertTrue(snapshot.reattachableCandidates(for: "com.other.app").isEmpty)
    }
}
