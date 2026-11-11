import CoreGraphics
import XCTest
@testable import DockMini

final class WindowPreviewAnchorTests: XCTestCase {
    private let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 800)
    private let dockFrame = CGRect(x: 300, y: 0, width: 600, height: 80)

    func testBottomPreviewCentersOnIconMidline() {
        let anchor = CGRect(x: 420, y: 10, width: 84, height: 60)
        let frame = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: .bottom,
            preferredWidth: 340,
            imageAspectRatio: 16.0 / 9.0,
            anchorFrame: anchor
        )

        XCTAssertEqual(frame.midX, anchor.midX, accuracy: 0.5)
    }

    func testSidePreviewCentersOnIconMidline() {
        let leftDock = CGRect(x: 0, y: 100, width: 80, height: 600)
        let anchor = CGRect(x: 10, y: 380, width: 60, height: 84)
        let frame = WindowPreviewGeometry.frame(
            dockFrame: leftDock,
            visibleFrame: visibleFrame,
            edge: .left,
            preferredWidth: 340,
            imageAspectRatio: 16.0 / 9.0,
            anchorFrame: anchor
        )

        XCTAssertEqual(frame.midY, anchor.midY, accuracy: 0.5)
    }

    func testWithoutAnchorPreviewFallsBackToDockCenter() {
        let frame = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: .bottom,
            preferredWidth: 340,
            imageAspectRatio: 16.0 / 9.0
        )

        XCTAssertEqual(frame.midX, dockFrame.midX, accuracy: 0.5)
    }

    func testAutomaticLayoutKeepsTheWindowProportionsWithNoLeftoverArea() {
        let layout = WindowPreviewGeometry.layout(
            preferredWidth: 360,
            imageAspectRatio: 0.5,
            chromeHeight: 40,
            availableWidth: 1000,
            availableHeight: 900,
            preferredHeight: nil
        )

        XCTAssertEqual(layout.imageSize.width / layout.imageSize.height, 0.5, accuracy: 0.001)
        XCTAssertEqual(layout.panelHeight, layout.imageSize.height + 40, accuracy: 0.001)
        XCTAssertEqual(layout.panelWidth, layout.imageSize.width + 2 * WindowPreviewGeometry.contentPadding, accuracy: 0.001)
    }

    func testAutomaticLayoutFitsTallWindowsInsideTheScreen() {
        let layout = WindowPreviewGeometry.layout(
            preferredWidth: 360,
            imageAspectRatio: 0.2,
            chromeHeight: 40,
            availableWidth: 1000,
            availableHeight: 500,
            preferredHeight: nil
        )

        XCTAssertLessThanOrEqual(layout.panelHeight, 500)
        XCTAssertEqual(layout.imageSize.width / layout.imageSize.height, 0.25, accuracy: 0.001)
    }
}
