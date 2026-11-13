import CoreGraphics
import XCTest
@testable import DockMini

final class WindowCaptureResolutionTests: XCTestCase {
    func testWideWindowPreservesAspectRatioInsteadOfForcingFourByThree() {
        let ratio = 16.0 / 9.0
        let size = WindowCaptureResolution.size(for: CGRect(x: 0, y: 0, width: 1920, height: 1080))

        XCTAssertEqual(size.width, 640)
        XCTAssertEqual(size.height, 360)
        XCTAssertEqual(size.width / size.height, ratio, accuracy: 0.001)
    }

    func testPortraitWindowUsesFullCaptureHeightAndPreservesAspectRatio() {
        let size = WindowCaptureResolution.size(for: CGRect(x: 0, y: 0, width: 540, height: 1080))

        XCTAssertEqual(size.width, 240)
        XCTAssertEqual(size.height, 480)
        XCTAssertEqual(size.width / size.height, 0.5, accuracy: 0.001)
    }

    func testSmallWindowIsNotUpscaledIntoAPaddedCaptureCanvas() {
        let size = WindowCaptureResolution.size(for: CGRect(x: 0, y: 0, width: 320, height: 400))

        XCTAssertEqual(size, CGSize(width: 320, height: 400))
    }

    func testOutputNeverExceedsCaptureLimits() {
        for frame in [
            CGRect(x: 0, y: 0, width: 4000, height: 500),
            CGRect(x: 0, y: 0, width: 500, height: 4000),
            CGRect(x: 0, y: 0, width: 1, height: 0),
        ] {
            let size = WindowCaptureResolution.size(for: frame)
            XCTAssertGreaterThanOrEqual(size.width, 1)
            XCTAssertGreaterThanOrEqual(size.height, 1)
            XCTAssertLessThanOrEqual(size.width, WindowCaptureResolution.maximumSize.width)
            XCTAssertLessThanOrEqual(size.height, WindowCaptureResolution.maximumSize.height)
        }
    }
}
