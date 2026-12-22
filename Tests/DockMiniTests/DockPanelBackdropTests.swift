import XCTest
@testable import DockMini

final class DockPanelBackdropTests: XCTestCase {
    /// The panel is the surface the user looks at all day, so a system that offers Liquid Glass
    /// renders it instead of the material.
    func testGlassIsUsedWhenAvailable() {
        XCTAssertEqual(DockPanelBackdrop.backdrop(isGlassAvailable: true), .glass)
    }

    /// Earlier systems have no glass, so they keep the system material.
    func testMaterialIsUsedWithoutGlass() {
        XCTAssertEqual(DockPanelBackdrop.backdrop(isGlassAvailable: false), .material)
    }

    /// The answer has to follow the running system rather than a fixed assumption.
    func testBackdropFollowsTheRunningSystem() {
        let expected: DockPanelBackdrop = GlassAvailability.isAvailable ? .glass : .material
        XCTAssertEqual(DockPanelBackdrop.backdrop(isGlassAvailable: GlassAvailability.isAvailable), expected)
    }

    /// The clip, the shape and the blank move area all round the panel with the same radius, so a
    /// change of the surface cannot leave one of them behind.
    func testThePanelRoundsItsCornersWithOneRadius() {
        XCTAssertEqual(DockPanelBackdrop.cornerRadius, 16)
    }
}
