import CoreGraphics
import XCTest
@testable import DockMini

final class DockInsertionIndicatorGeometryTests: XCTestCase {
    private let frames = [
        CGRect(x: 10, y: 10, width: 80, height: 60),
        CGRect(x: 100, y: 10, width: 80, height: 60),
    ]

    func testBottomEdgeIndicatorSitsBetweenItemsInTheSpacing() {
        let rect = DockInsertionIndicatorGeometry.rect(forInsertionAt: 1, itemFrames: frames, edge: .bottom, spacing: 10)

        XCTAssertEqual(rect?.midX, 95)
        XCTAssertEqual(rect?.minY, 10)
        XCTAssertEqual(rect?.height, 60)
        XCTAssertEqual(rect?.width, DockInsertionIndicatorGeometry.thickness)
    }

    func testBottomEdgeIndicatorAppearsAfterLastItem() {
        let rect = DockInsertionIndicatorGeometry.rect(forInsertionAt: 2, itemFrames: frames, edge: .bottom, spacing: 10)

        XCTAssertEqual(rect?.midX, 185)
    }

    func testVerticalEdgeIndicatorIsHorizontalAcrossTheItem() {
        let verticalFrames = [
            CGRect(x: 10, y: 10, width: 60, height: 80),
            CGRect(x: 10, y: 100, width: 60, height: 80),
        ]

        let rect = DockInsertionIndicatorGeometry.rect(forInsertionAt: 0, itemFrames: verticalFrames, edge: .left, spacing: 20)

        XCTAssertEqual(rect?.midY, 0)
        XCTAssertEqual(rect?.minX, 10)
        XCTAssertEqual(rect?.width, 60)
    }

    func testEmptyFramesProduceNoIndicator() {
        XCTAssertNil(DockInsertionIndicatorGeometry.rect(forInsertionAt: 0, itemFrames: [], edge: .bottom, spacing: 10))
    }
}
