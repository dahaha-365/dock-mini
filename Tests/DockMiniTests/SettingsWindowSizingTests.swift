import XCTest
@testable import DockMini

final class SettingsWindowSizingTests: XCTestCase {
    func testDefaultHeightIsSixtySixPercentOfScreenHeight() {
        XCTAssertEqual(SettingsWindowSizing.defaultContentHeight(forScreenHeight: 1000), 660)
        XCTAssertEqual(SettingsWindowSizing.defaultContentHeight(forScreenHeight: 900), 594)
    }

    func testDefaultHeightNeverDropsBelowMinimum() {
        XCTAssertEqual(SettingsWindowSizing.defaultContentHeight(forScreenHeight: 500), SettingsWindowSizing.minimumContentHeight)
    }
}
