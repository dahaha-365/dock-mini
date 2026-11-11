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

final class TitleMarqueeTests: XCTestCase {
    func testTravelStartsAtZeroAndAdvancesWithTime() {
        XCTAssertEqual(TitleMarquee.travel(elapsed: 0, textWidth: 200), 0)
        XCTAssertEqual(TitleMarquee.travel(elapsed: 1, textWidth: 200), TitleMarquee.speed, accuracy: 0.001)
    }

    func testTravelWrapsOnceCycleIsComplete() {
        let cycle = 200 + TitleMarquee.gap
        let elapsed = Double(cycle) / TitleMarquee.speed
        XCTAssertEqual(TitleMarquee.travel(elapsed: elapsed, textWidth: 200), 0, accuracy: 0.001)
        XCTAssertLessThan(TitleMarquee.travel(elapsed: elapsed + 0.5, textWidth: 200), cycle)
    }

    func testResizeInsetIsWhatIsLeftAroundTheItemCell() {
        let thick = DockConfiguration(edge: .left, dockLength: 360, thickness: 68, iconSize: 42)
        let thin = DockConfiguration(edge: .left, dockLength: 360, thickness: 48, iconSize: 42)

        XCTAssertEqual(DockItemLayout.resizeInset(for: thick), DockItemLayout.resizeBandDepth, accuracy: 0.01)
        XCTAssertEqual(DockItemLayout.resizeInset(for: thin), DockItemLayout.resizeBandDepth, accuracy: 0.01)
    }

    func testVerticalDockReservesTitleBandBelowLastItem() {
        let vertical = DockConfiguration(edge: .left, dockLength: 360, thickness: 68, itemSpacing: 8)
        let bottom = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, itemSpacing: 8)

        XCTAssertEqual(DockItemLayout.requiredLength(itemCount: 0, for: vertical), 20 + DockItemLayout.titleBandHeight)
        XCTAssertEqual(DockItemLayout.requiredLength(itemCount: 0, for: bottom), 20)
    }

    func testItemHitRegionIsATightSquareCenteredOnTheIcon() {
        let configuration = DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68, iconSize: 42)
        let cell = CGRect(x: 100, y: 10, width: 84, height: 58)

        let hit = DockItemLayout.hitFrame(forItemFrame: cell, configuration: configuration)

        XCTAssertEqual(hit.width, hit.height, accuracy: 0.01)
        XCTAssertEqual(hit.width, 42 + 2 * DockItemLayout.hitPadding, accuracy: 0.01)
        XCTAssertEqual(hit.midX, cell.midX, accuracy: 0.01)
        XCTAssertEqual(hit.midY, cell.midY, accuracy: 0.01)
    }
}
