import Combine
import XCTest
@testable import DockMini

@MainActor
final class DockHoverSettleTests: XCTestCase {
    private func waitUntil(
        _ condition: () -> Bool,
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("Timed out waiting for the hover state", file: file, line: line)
    }

    func testHoverIsAppliedOnlyAfterThePointerSettles() async {
        let settle = DockHoverSettle(delay: .milliseconds(30))
        let id = UUID()

        settle.pointerEntered(id)
        XCTAssertNil(settle.hoveredWindowID, "The pointer has not settled on the item yet")

        await waitUntil { settle.hoveredWindowID == id }
    }

    /// Sweeping across the panel must not apply hover feedback for every item the pointer passes.
    func testSweepingAcrossItemsAppliesNoHoverState() async {
        let settle = DockHoverSettle(delay: .milliseconds(30))
        var applied: [UUID?] = []
        // The publisher replays its current value on subscription, which is the initial nil.
        let cancellable = settle.$hoveredWindowID.dropFirst().sink { applied.append($0) }
        _ = applied.count
        defer { cancellable.cancel() }
        let first = UUID()
        let second = UUID()

        settle.pointerEntered(first)
        settle.pointerExited(first)
        settle.pointerEntered(second)
        settle.pointerExited(second)
        try? await Task.sleep(for: .milliseconds(120))

        XCTAssertNil(settle.hoveredWindowID)
        XCTAssertTrue(applied.compactMap { $0 }.isEmpty, "No item may be hovered while the pointer sweeps across the panel")
    }

    func testTheItemThePointerSettlesOnLastWins() async {
        let settle = DockHoverSettle(delay: .milliseconds(30))
        let first = UUID()
        let second = UUID()

        settle.pointerEntered(first)
        settle.pointerEntered(second)
        await waitUntil { settle.hoveredWindowID == second }

        XCTAssertEqual(settle.hoveredWindowID, second)
    }

    func testLeavingAnAppliedItemClearsItRightAway() async {
        let settle = DockHoverSettle(delay: .milliseconds(20))
        let id = UUID()

        settle.pointerEntered(id)
        await waitUntil { settle.hoveredWindowID == id }
        settle.pointerExited(id)

        XCTAssertNil(settle.hoveredWindowID)
    }

    func testLeavingAnotherItemKeepsTheHoveredOne() async {
        let settle = DockHoverSettle(delay: .milliseconds(20))
        let hovered = UUID()
        let other = UUID()

        settle.pointerEntered(hovered)
        await waitUntil { settle.hoveredWindowID == hovered }
        settle.pointerExited(other)

        XCTAssertEqual(settle.hoveredWindowID, hovered)
    }
}
