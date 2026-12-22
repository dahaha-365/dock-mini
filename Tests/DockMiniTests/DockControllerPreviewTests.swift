import AppKit
import XCTest
@testable import DockMini

@MainActor
final class DockControllerPreviewTests: XCTestCase {
    private func makeWindow(id: UInt32) -> PinnedWindow {
        PinnedWindow(candidate: WindowCandidate(
            windowID: id,
            processIdentifier: 500,
            bundleIdentifier: "com.example.app",
            title: "Window \(id)",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 400, height: 300)
        ))
    }

    private func makeImage(width: Int = 8, height: Int = 8) throws -> CGImage {
        let context = try XCTUnwrap(CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        return try XCTUnwrap(context.makeImage())
    }

    /// A still of a window that is not on screen is its last content, so the panel says so instead
    /// of presenting the image as a live view.
    func testAStillOfAWindowThatIsNotOnScreenIsAnnotated() throws {
        XCTAssertEqual(
            DockController.previewMessage(
                for: try makeImage(),
                error: .windowNotVisible,
                language: .englishUS
            ),
            DockStrings.text(.windowNotVisibleStill, language: .englishUS)
        )
    }

    func testALiveFrameHasNoMessage() throws {
        XCTAssertNil(DockController.previewMessage(for: try makeImage(), error: nil, language: .englishUS))
    }

    func testAWindowThatIsNotOnScreenWithoutAStillKeepsItsMessage() {
        XCTAssertEqual(
            DockController.previewMessage(for: nil, error: .windowNotVisible, language: .englishUS),
            DockStrings.text(.windowNotVisible, language: .englishUS)
        )
    }

    /// Stage Manager can move a window into a strip where the window server hands out no content
    /// for it, so the last frame of the session is shown with the note that the window is not on screen.
    func testALivePreviewWithoutContentShowsTheLastFrameWithTheNote() throws {
        let lastFrame = try makeImage(width: 12, height: 8)
        let fallback = DockController.livePreviewFallback(
            lastFrame: lastFrame,
            error: .windowNotVisible,
            language: .englishUS
        )
        XCTAssertTrue(fallback.image === lastFrame)
        XCTAssertEqual(fallback.message, DockStrings.text(.windowNotVisibleStill, language: .englishUS))
    }

    func testALivePreviewWithoutContentAndWithoutALastFrameKeepsTheMessage() {
        let fallback = DockController.livePreviewFallback(
            lastFrame: nil,
            error: .windowNotVisible,
            language: .englishUS
        )
        XCTAssertNil(fallback.image)
        XCTAssertEqual(fallback.message, DockStrings.text(.windowNotVisible, language: .englishUS))
    }

    /// The last frame is only for a window that is not on screen. Another failure is reported as it
    /// is, so a stale image cannot hide a real problem.
    func testAnotherLivePreviewFailureNeverShowsTheLastFrame() throws {
        let fallback = DockController.livePreviewFallback(
            lastFrame: try makeImage(),
            error: .windowNoLongerAvailable,
            language: .englishUS
        )
        XCTAssertNil(fallback.image)
        XCTAssertEqual(fallback.message, DragMonitorStatus.previewUnavailable.message)
    }

    func testLeavingAnItemWhosePreviewHasNotStartedStopsTheRunningPreview() async {
        let controller = DockController()
        var stopPreviewCount = 0
        var previewedWindows: [UUID] = []
        controller.onStopPreview = { stopPreviewCount += 1 }
        controller.onPreviewWindow = { window, deliver in
            previewedWindows.append(window.id)
            deliver(nil, nil)
        }
        controller.apply(DockConfiguration(previewMode: .live))
        let first = makeWindow(id: 1)
        let second = makeWindow(id: 2)

        controller.previewEntered(first)
        try? await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(previewedWindows, [first.id])
        XCTAssertEqual(controller.activePreviewWindowID, first.id)

        // The pointer moves onto another item and leaves it before its preview could start.
        controller.previewEntered(second)
        controller.previewExited()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(stopPreviewCount, 1, "The preview of the previous item is closed and its capture stops")
        XCTAssertNil(controller.activePreviewWindowID)
    }

    func testLeavingAnItemAfterItsPreviewStartedStopsItAfterTheGracePeriod() async {
        let controller = DockController()
        var stopPreviewCount = 0
        controller.onStopPreview = { stopPreviewCount += 1 }
        controller.onPreviewWindow = { _, deliver in deliver(nil, nil) }
        controller.apply(DockConfiguration(previewMode: .live))
        let window = makeWindow(id: 1)

        controller.previewEntered(window)
        try? await Task.sleep(for: .milliseconds(400))
        controller.previewExited()
        XCTAssertEqual(stopPreviewCount, 0, "The grace period keeps the preview open")

        try? await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(stopPreviewCount, 1)
    }
}
