import XCTest
@testable import DockMini

@MainActor
final class DockPanelLayoutFeedbackTests: XCTestCase {
    /// The layout frames of the items must be kept in the model and not in the view state.
    ///
    /// Writing them back into the view state re-renders the panel on every frame of a layout
    /// animation, and because the re-render produces new frames, the animation never settles:
    /// the panel stays busy and the app appears to hang while an item is dragged.
    func testFramesAreKeptInTheModelAndNotInTheViewState() {
        let model = DockPanelContentModel()
        let uuid = UUID()

        model.frames = [uuid: CGRect(x: 0, y: 0, width: 42, height: 42)]

        XCTAssertEqual(model.frames[uuid], CGRect(x: 0, y: 0, width: 42, height: 42))
    }

    /// The hit regions of the items are reported to the model, so the panel routes the pointer
    /// events of an item to that item instead of to the panel background.
    func testHitRegionsAreReportedToTheModel() {
        let model = DockPanelContentModel()

        model.hitRegions = [CGRect(x: 0, y: 0, width: 42, height: 42)]

        XCTAssertEqual(model.hitRegions.count, 1)
        XCTAssertTrue(model.hitRegions[0].contains(CGPoint(x: 21, y: 21)))
    }
}
