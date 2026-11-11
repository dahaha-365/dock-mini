import CoreGraphics
import XCTest
@testable import DockMini

final class DockPanelLengthTests: XCTestCase {
    private let visibleFrame = CGRect(x: 0, y: 0, width: 1000, height: 800)

    func testConfiguredLengthIsKeptWhenItemsFit() {
        let configuration = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, itemSpacing: 8)

        XCTAssertEqual(
            DockPanelGeometry.panelLength(for: configuration, itemCount: 3, visibleFrame: visibleFrame),
            360
        )
    }

    func testRequiredLengthIncludesEdgePaddingAndSpacing() {
        let configuration = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, itemSpacing: 8)

        XCTAssertEqual(DockItemLayout.requiredLength(itemCount: 3, for: configuration), 20 + 3 * 84 + 2 * 8)
        XCTAssertEqual(DockItemLayout.requiredLength(itemCount: 0, for: configuration), 20)
    }

    func testLengthGrowsToFitMoreItems() {
        let configuration = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, itemSpacing: 8)

        XCTAssertEqual(
            DockPanelGeometry.panelLength(for: configuration, itemCount: 10, visibleFrame: visibleFrame),
            20 + 10 * 84 + 9 * 8
        )
    }

    func testLengthIsCappedAtVisibleEdgeMinusClearance() {
        let configuration = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, itemSpacing: 8)

        XCTAssertEqual(
            DockPanelGeometry.panelLength(for: configuration, itemCount: 40, visibleFrame: visibleFrame),
            1000 - 2 * DockEdgeSnapResolver.edgeClearance
        )
    }

    func testVerticalEdgeGrowsAlongHeight() {
        let configuration = DockConfiguration(edge: .left, dockLength: 360, thickness: 68, itemSpacing: 8)
        let frame = DockPanelGeometry.frame(for: configuration, in: visibleFrame, itemCount: 12)

        XCTAssertEqual(frame.height, DockPanelGeometry.panelLength(for: configuration, itemCount: 12, visibleFrame: visibleFrame))
        XCTAssertGreaterThan(frame.height, 360)
    }

    func testTitleCapsuleIsCappedAtOneAndAHalfTimesTheIcon() {
        let configuration = DockConfiguration(edge: .left, dockLength: 360, thickness: 68, iconSize: 42)

        XCTAssertEqual(DockItemLayout.titleMaximumWidth(for: configuration), 42 * 1.5, accuracy: 0.01)
    }
}
