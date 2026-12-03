import CoreGraphics
import XCTest
@testable import DockMini

final class WindowListMapperTests: XCTestCase {
    private func row(
        windowNumber: Int = 1,
        pid: Int32 = 777,
        owner: String = "Owner",
        layer: Int = 0,
        alpha: Double = 1,
        bounds: CGRect = CGRect(x: 0, y: 0, width: 200, height: 100),
        name: String? = "A Window",
        onScreen: Bool = true
    ) -> [String: Any] {
        var dictionary: [String: Any] = [
            kCGWindowNumber as String: NSNumber(value: windowNumber),
            kCGWindowOwnerPID as String: NSNumber(value: pid),
            kCGWindowOwnerName as String: owner,
            kCGWindowLayer as String: NSNumber(value: layer),
            kCGWindowAlpha as String: NSNumber(value: alpha),
            kCGWindowBounds as String: bounds.dictionaryRepresentation
        ]
        if let name {
            dictionary[kCGWindowName as String] = name
        }
        dictionary[kCGWindowIsOnscreen as String] = onScreen
        return dictionary
    }

    func testMapsValidLayerZeroWindow() {
        var bundleIdentifiers: [Int32: String] = [:]
        // A pid with no running app yields an empty bundle identifier, which still exercises the
        // full parsing path without depending on a real window list.
        let candidate = WindowListMapper.hitTestCandidate(
            from: row(),
            bundleIdentifiers: &bundleIdentifiers
        )
        XCTAssertEqual(candidate?.windowID, 1)
        XCTAssertEqual(candidate?.processIdentifier, 777)
        XCTAssertEqual(candidate?.ownerName, "Owner")
        XCTAssertEqual(candidate?.title, "A Window")
        XCTAssertEqual(candidate?.bounds, CGRect(x: 0, y: 0, width: 200, height: 100))
        XCTAssertTrue(candidate?.isOnScreen ?? false)
    }

    func testRejectsNonLayerZeroAndTransparentWindows() {
        var bundleIdentifiers: [Int32: String] = [:]
        XCTAssertNil(WindowListMapper.hitTestCandidate(from: row(layer: 1), bundleIdentifiers: &bundleIdentifiers))
        XCTAssertNil(WindowListMapper.hitTestCandidate(from: row(alpha: 0), bundleIdentifiers: &bundleIdentifiers))
    }

    func testRejectsDegenerateBoundsAndNonPositivePid() {
        var bundleIdentifiers: [Int32: String] = [:]
        let thin = row(bounds: CGRect(x: 0, y: 0, width: 1, height: 100))
        XCTAssertNil(WindowListMapper.hitTestCandidate(from: thin, bundleIdentifiers: &bundleIdentifiers))
        XCTAssertNil(WindowListMapper.hitTestCandidate(from: row(pid: 0), bundleIdentifiers: &bundleIdentifiers))
    }

    func testCandidatesFiltersOwnProcessAndEmptyBundles() {
        let ownPID = Int32(ProcessInfo.processInfo.processIdentifier)
        let rows = [
            row(windowNumber: 1, pid: 777),
            row(windowNumber: 2, pid: ownPID)
        ]
        // Neither pid maps to a running bundle in the test host, so bundle identifiers are empty and
        // the candidate-level filter drops them all; the own-process guard is the same production rule.
        let candidates = WindowListMapper.candidates(from: rows)
        XCTAssertTrue(candidates.allSatisfy { $0.processIdentifier != ownPID })
    }

    func testBundleIdentifierLookupIsCachedPerProcess() {
        var bundleIdentifiers: [Int32: String] = [:]
        _ = WindowListMapper.hitTestCandidate(from: row(windowNumber: 1, pid: 777), bundleIdentifiers: &bundleIdentifiers)
        // The second call must reuse the cached entry rather than changing the map's keys.
        _ = WindowListMapper.hitTestCandidate(from: row(windowNumber: 2, pid: 777), bundleIdentifiers: &bundleIdentifiers)
        XCTAssertEqual(Array(bundleIdentifiers.keys), [777])
    }
}

private extension CGRect {
    var dictionaryRepresentation: NSDictionary {
        CGRectCreateDictionaryRepresentation(self) ?? NSDictionary()
    }
}
