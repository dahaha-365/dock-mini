import XCTest
@testable import DockMini

final class SettingsWindowSizingTests: XCTestCase {
    func testDefaultHeightIsOnePointSixTimesThePreviousDefault() {
        XCTAssertEqual(SettingsWindowSizing.defaultContentHeight(forScreenHeight: 1000), 1056)
        XCTAssertEqual(SettingsWindowSizing.defaultContentHeight(forScreenHeight: 900), 950, accuracy: 1)
    }

    func testDefaultHeightIsCappedToKeepTheWindowAccessible() {
        XCTAssertEqual(
            SettingsWindowSizing.defaultContentHeight(forScreenHeight: 1000, maximumContentHeight: 800),
            800
        )
    }

    func testDefaultHeightNeverDropsBelowAbsoluteMinimum() {
        XCTAssertEqual(
            SettingsWindowSizing.defaultContentHeight(forScreenHeight: 300, maximumContentHeight: 200),
            SettingsWindowSizing.absoluteMinimumContentHeight
        )
    }

    func testMinimumWindowHeightIs620PointsWhenScreenAllowsIt() {
        XCTAssertEqual(
            SettingsWindowSizing.minimumWindowContentHeight(maximumContentHeight: 800),
            620
        )
    }

    func testMinimumWindowHeightShrinksToFitShortScreens() {
        XCTAssertEqual(
            SettingsWindowSizing.minimumWindowContentHeight(maximumContentHeight: 540),
            540
        )
        XCTAssertEqual(
            SettingsWindowSizing.minimumWindowContentHeight(maximumContentHeight: 300),
            420
        )
    }
}
