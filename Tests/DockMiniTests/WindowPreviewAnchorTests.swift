import AppKit
import CoreGraphics
import XCTest
@testable import DockMini

final class WindowPreviewAnchorTests: XCTestCase {
    private let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 800)
    private let dockFrame = CGRect(x: 300, y: 0, width: 600, height: 80)

    func testPreviewHeaderReservesSpaceForTwoStandardBodyTextLines() {
        let bodyFont = NSFont.preferredFont(forTextStyle: .body)
        let lineHeight = bodyFont.ascender - bodyFont.descender + bodyFont.leading

        XCTAssertGreaterThanOrEqual(
            WindowPreviewGeometry.headerAreaHeight,
            2 * lineHeight + 2
        )
    }

    func testBottomPreviewCentersOnIconMidline() {
        let anchor = CGRect(x: 420, y: 10, width: 84, height: 60)
        let frame = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: .bottom,
            panelSize: CGSize(width: 340, height: 250),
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
            panelSize: CGSize(width: 340, height: 250),
            anchorFrame: anchor
        )

        XCTAssertEqual(frame.midY, anchor.midY, accuracy: 0.5)
    }

    func testWithoutAnchorPreviewFallsBackToDockCenter() {
        let frame = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: .bottom,
            panelSize: CGSize(width: 340, height: 250)
        )

        XCTAssertEqual(frame.midX, dockFrame.midX, accuracy: 0.5)
    }

    func testShortImageFillsWidthAndShrinksPanelHeight() {
        let layout = WindowPreviewGeometry.layout(
            panelWidth: 360,
            imageAspectRatio: 16.0 / 9.0,
            availableWidth: 1000,
            availableHeight: 900
        )

        XCTAssertEqual(layout.panelSize.width, 360)
        XCTAssertEqual(layout.imageSize.width, 360 - 2 * WindowPreviewGeometry.contentPadding, accuracy: 0.01)
        XCTAssertEqual(layout.panelSize.height, layout.imageSize.height + WindowPreviewGeometry.chromeHeight, accuracy: 0.01)
        XCTAssertLessThan(layout.panelSize.height, 360 * WindowPreviewGeometry.maximumHeightRatio)
    }

    func testTallImageCapsPanelAtThreeQuartersOfWidthAndShrinksTheImage() {
        let layout = WindowPreviewGeometry.layout(
            panelWidth: 360,
            imageAspectRatio: 0.5,
            availableWidth: 1000,
            availableHeight: 900
        )

        XCTAssertEqual(layout.panelSize.height, 360 * WindowPreviewGeometry.maximumHeightRatio, accuracy: 0.01)
        XCTAssertLessThan(layout.imageSize.width, 360 - 2 * WindowPreviewGeometry.contentPadding)
        XCTAssertEqual(layout.imageSize.width / layout.imageSize.height, 0.5, accuracy: 0.001)
    }

    func testImageAlwaysKeepsItsProportions() {
        for ratio in [0.3, 0.75, 1.0, 1.78, 3.0] {
            let layout = WindowPreviewGeometry.layout(
                panelWidth: 360,
                imageAspectRatio: ratio,
                availableWidth: 1000,
                availableHeight: 900
            )
            XCTAssertEqual(layout.imageSize.width / layout.imageSize.height, ratio, accuracy: 0.001)
            XCTAssertEqual(
                layout.panelSize.height,
                layout.imageSize.height + WindowPreviewGeometry.chromeHeight,
                accuracy: 0.01,
                "panel must end exactly under the image for ratio \(ratio)"
            )
        }
    }

    func testPanelNeverExceedsAvailableSpace() {
        let layout = WindowPreviewGeometry.layout(
            panelWidth: 640,
            imageAspectRatio: 0.25,
            availableWidth: 476,
            availableHeight: 296
        )

        XCTAssertLessThanOrEqual(layout.panelSize.width, 476)
        XCTAssertLessThanOrEqual(layout.panelSize.height, 296)
    }
}
