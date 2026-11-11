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

    func testAutomaticHeightMatchesImageAndContentChrome() {
        let chrome = WindowPreviewGeometry.contentChromeHeight(hasAppName: true, hasWindowTitle: true)
        let frame = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: .bottom,
            preferredWidth: 360,
            imageAspectRatio: 16.0 / 9.0,
            chromeHeight: chrome
        )

        XCTAssertEqual(frame.height, (360 - 16) * 9 / 16 + chrome, accuracy: 0.01)
    }

    func testChromeShrinksWithoutWindowTitleOrAppName() {
        XCTAssertLessThan(
            WindowPreviewGeometry.contentChromeHeight(hasAppName: true, hasWindowTitle: false),
            WindowPreviewGeometry.contentChromeHeight(hasAppName: true, hasWindowTitle: true)
        )
        XCTAssertEqual(WindowPreviewGeometry.contentChromeHeight(hasAppName: false, hasWindowTitle: false), 16)
    }
}
