import CoreGraphics
import XCTest
@testable import DockMini

final class DockTitlePlacementTests: XCTestCase {
    private let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 800)

    func testBottomTitleSitsAboveDockCenteredOnIcon() {
        let dockFrame = CGRect(x: 300, y: 0, width: 600, height: 68)
        let anchor = CGRect(x: 420, y: 10, width: 84, height: 50)
        let origin = DockTitlePlacement.origin(
            size: CGSize(width: 120, height: 20),
            anchor: anchor,
            dockFrame: dockFrame,
            edge: .bottom,
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(origin.x + 60, anchor.midX, accuracy: 0.01)
        XCTAssertEqual(origin.y, dockFrame.maxY + DockTitlePlacement.gap, accuracy: 0.01)
    }

    func testLeftTitleSitsBesideDockCenteredOnIcon() {
        let dockFrame = CGRect(x: 0, y: 100, width: 68, height: 600)
        let anchor = CGRect(x: 10, y: 380, width: 48, height: 60)
        let origin = DockTitlePlacement.origin(
            size: CGSize(width: 100, height: 20),
            anchor: anchor,
            dockFrame: dockFrame,
            edge: .left,
            visibleFrame: visibleFrame
        )

        XCTAssertEqual(origin.x, dockFrame.maxX + DockTitlePlacement.gap, accuracy: 0.01)
        XCTAssertEqual(origin.y + 10, anchor.midY, accuracy: 0.01)
    }

    func testTitleStaysInsideVisibleFrame() {
        let dockFrame = CGRect(x: 0, y: 0, width: 600, height: 68)
        let anchor = CGRect(x: 0, y: 0, width: 84, height: 50)
        let origin = DockTitlePlacement.origin(
            size: CGSize(width: 160, height: 20),
            anchor: anchor,
            dockFrame: dockFrame,
            edge: .bottom,
            visibleFrame: visibleFrame
        )

        XCTAssertGreaterThanOrEqual(origin.x, visibleFrame.minX + DockTitlePlacement.screenMargin)
    }
}
