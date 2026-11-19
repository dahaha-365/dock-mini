import XCTest
@testable import DockMini

final class ToastLevelTests: XCTestCase {
    /// A notice must carry the level of the situation it reports, so the user can tell a failure
    /// from a hint at a glance.
    func testPermissionAndMonitoringProblemsAreReportedAsErrors() {
        XCTAssertEqual(ToastLevel.level(for: .inputMonitoringRequired), .error)
        XCTAssertEqual(ToastLevel.level(for: .accessibilityDenied), .error)
        XCTAssertEqual(ToastLevel.level(for: .eventTapUnavailable), .error)
        XCTAssertEqual(ToastLevel.level(for: .eventTapDisabled), .error)
    }

    func testDropProblemsAreReportedAsWarnings() {
        XCTAssertEqual(ToastLevel.level(for: .windowNotPinned), .warning)
        XCTAssertEqual(ToastLevel.level(for: .windowNoLongerAvailable), .warning)
        XCTAssertEqual(ToastLevel.level(for: .windowAlreadyPinned), .warning)
        XCTAssertEqual(ToastLevel.level(for: .outsideDropTarget), .warning)
    }

    func testNeutralStatusesAreReportedAsInformation() {
        XCTAssertEqual(ToastLevel.level(for: .stopped), .info)
        XCTAssertEqual(ToastLevel.level(for: .listening), .info)
        XCTAssertEqual(ToastLevel.level(for: .previewUnavailable), .info)
    }

    func testEveryLevelHasItsOwnSymbol() {
        let symbols = Set([ToastLevel.info, .success, .warning, .error].map(\.symbolName))
        XCTAssertEqual(symbols.count, 4)
    }
}
