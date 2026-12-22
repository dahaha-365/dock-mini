import CoreGraphics
import XCTest
@testable import DockMini

/// Records what a gesture asks the monitor to do, so the gesture logic is exercised without an event tap.
@MainActor
private final class DragGestureRecorder {
    var resolvedPoints: [CGPoint] = []
    var droppedCandidates: [WindowCandidate] = []
    var droppedPoints: [CGPoint] = []
    var statuses: [DragMonitorStatus] = []
    var dragLocations: [(point: CGPoint, candidate: WindowCandidate?)] = []
    var endedCount = 0
    var dropResult: WindowPinResult = .pinned
    /// Simulated latency of the window resolution, so a drop can arrive before it completes.
    var resolutionDelay: Duration = .zero
    var candidateToResolve: WindowCandidate?
    var dropTarget = CGRect(x: 0, y: 0, width: 50, height: 400)
    var ignoredOrigin: CGRect?
}

@MainActor
final class WindowDragMonitorGestureTests: XCTestCase {
    private let origin = CGPoint(x: 300, y: 300)
    private let insideDock = CGPoint(x: 20, y: 200)
    private let outsideDock = CGPoint(x: 400, y: 200)

    private func makeCandidate() -> WindowCandidate {
        WindowCandidate(
            windowID: 11,
            processIdentifier: 110,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 200, y: 100, width: 400, height: 300)
        )
    }

    private func makeMonitor(_ recorder: DragGestureRecorder) -> WindowDragMonitor {
        let monitor = WindowDragMonitor()
        monitor.configure(
            candidateAtPoint: { point in
                recorder.resolvedPoints.append(point)
                if recorder.resolutionDelay > .zero {
                    try? await Task.sleep(for: recorder.resolutionDelay)
                }
                return recorder.candidateToResolve
            },
            isDropTarget: { recorder.dropTarget.contains($0) },
            shouldIgnoreDragOrigin: { recorder.ignoredOrigin?.contains($0) ?? false },
            onDragLocation: { point, candidate in
                recorder.dragLocations.append((point, candidate))
            },
            onDragEnded: { recorder.endedCount += 1 },
            onDrop: { candidate, point in
                recorder.droppedCandidates.append(candidate)
                recorder.droppedPoints.append(point)
                return recorder.dropResult
            },
            onStatusChange: { recorder.statuses.append($0) }
        )
        return monitor
    }

    /// Lets the monitor's main-actor tasks run until the condition holds.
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
        XCTFail("Timed out waiting for the gesture to finish", file: file, line: line)
    }

    private func drag(_ monitor: WindowDragMonitor, from start: CGPoint, to point: CGPoint) {
        monitor.handle(type: .leftMouseDown, location: start)
        monitor.handle(type: .leftMouseDragged, location: point)
    }

    func testMouseDownDoesNotResolveTheWindowUnderThePointer() {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        let monitor = makeMonitor(recorder)

        monitor.handle(type: .leftMouseDown, location: origin)

        XCTAssertTrue(recorder.resolvedPoints.isEmpty)
    }

    func testClickWithoutMovementNeverResolvesAWindow() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        let monitor = makeMonitor(recorder)

        monitor.handle(type: .leftMouseDown, location: origin)
        monitor.handle(type: .leftMouseUp, location: origin)
        await waitUntil { recorder.endedCount == 1 }

        XCTAssertTrue(recorder.resolvedPoints.isEmpty)
        XCTAssertTrue(recorder.droppedCandidates.isEmpty)
    }

    func testWindowIsResolvedOnceAfterTheDragCrossesTheThreshold() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        let monitor = makeMonitor(recorder)

        monitor.handle(type: .leftMouseDown, location: origin)
        monitor.handle(type: .leftMouseDragged, location: CGPoint(x: origin.x + 3, y: origin.y))
        XCTAssertTrue(recorder.resolvedPoints.isEmpty, "A drag below the threshold is not a window drag yet")

        monitor.handle(type: .leftMouseDragged, location: CGPoint(x: origin.x + 12, y: origin.y))
        await waitUntil { !recorder.resolvedPoints.isEmpty }
        monitor.handle(type: .leftMouseDragged, location: CGPoint(x: origin.x + 40, y: origin.y))
        try? await Task.sleep(for: .milliseconds(30))

        XCTAssertEqual(recorder.resolvedPoints, [CGPoint(x: origin.x + 12, y: origin.y)])
    }

    func testDropOnTheDockPinsTheResolvedWindow() async {
        let recorder = DragGestureRecorder()
        let candidate = makeCandidate()
        recorder.candidateToResolve = candidate
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        await waitUntil { !recorder.resolvedPoints.isEmpty }
        monitor.handle(type: .leftMouseUp, location: insideDock)
        await waitUntil { recorder.endedCount == 1 }

        XCTAssertEqual(recorder.droppedCandidates, [candidate])
        XCTAssertEqual(recorder.droppedPoints, [insideDock])
        XCTAssertEqual(recorder.statuses.last, .listening)
    }

    func testDropThatArrivesBeforeTheWindowIsResolvedStillPins() async {
        let recorder = DragGestureRecorder()
        let candidate = makeCandidate()
        recorder.candidateToResolve = candidate
        recorder.resolutionDelay = .milliseconds(80)
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        XCTAssertTrue(recorder.droppedCandidates.isEmpty, "The event-tap callback must not wait for the resolution")

        await waitUntil { recorder.endedCount == 1 }
        XCTAssertEqual(recorder.droppedCandidates, [candidate])
    }

    func testDropOutsideTheDockIsRejectedWithoutDropping() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x + 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: outsideDock)
        await waitUntil { recorder.endedCount == 1 }

        XCTAssertTrue(recorder.droppedCandidates.isEmpty)
        XCTAssertEqual(recorder.statuses.last, .outsideDropTarget)
    }

    func testDropWithoutAnEligibleWindowReportsWindowNotPinned() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = nil
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        await waitUntil { recorder.endedCount == 1 }

        XCTAssertTrue(recorder.droppedCandidates.isEmpty)
        XCTAssertEqual(recorder.statuses.last, .windowNotPinned)
    }

    func testDropTheOwnerRejectsAsStaleReportsWindowNoLongerAvailable() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        recorder.dropResult = .stale
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        await waitUntil { recorder.endedCount == 1 }

        XCTAssertEqual(recorder.statuses.last, .windowNoLongerAvailable)
    }

    func testDisabledTapCancelsAPendingDrop() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        recorder.resolutionDelay = .milliseconds(80)
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .tapDisabledByTimeout, location: CGPoint(x: origin.x - 30, y: origin.y))
        try? await Task.sleep(for: .milliseconds(200))

        XCTAssertTrue(recorder.droppedCandidates.isEmpty)
        XCTAssertEqual(recorder.endedCount, 1)
    }

    func testDragOriginatingInsideThePanelIsIgnored() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        recorder.ignoredOrigin = CGRect(x: 250, y: 250, width: 200, height: 200)
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertTrue(recorder.resolvedPoints.isEmpty)
        XCTAssertTrue(recorder.droppedCandidates.isEmpty)
    }

    func testSecondGestureResolvesItsOwnWindow() async {
        let recorder = DragGestureRecorder()
        recorder.candidateToResolve = makeCandidate()
        let monitor = makeMonitor(recorder)

        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        await waitUntil { recorder.endedCount == 1 }
        drag(monitor, from: origin, to: CGPoint(x: origin.x - 20, y: origin.y))
        monitor.handle(type: .leftMouseUp, location: insideDock)
        await waitUntil { recorder.endedCount == 2 }

        XCTAssertEqual(recorder.resolvedPoints.count, 2)
        XCTAssertEqual(recorder.droppedCandidates.count, 2)
    }

    // MARK: Event mask

    func testSessionEventMaskCoversOnlyTheDragGestureEvents() {
        let expected = (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.leftMouseDragged.rawValue)
            | (1 << CGEventType.leftMouseUp.rawValue)

        XCTAssertEqual(WindowDragMonitor.sessionEventMask, CGEventMask(expected))
    }

    /// The two tap-disabled events cannot be expressed in an event mask: their raw values lie far
    /// beyond the mask's width, so the shift yields zero. macOS delivers them to the callback anyway.
    func testTapDisabledEventsCannotBeExpressedInAnEventMask() {
        XCTAssertEqual(CGEventMask(1) << CGEventType.tapDisabledByTimeout.rawValue, 0)
        XCTAssertEqual(CGEventMask(1) << CGEventType.tapDisabledByUserInput.rawValue, 0)
    }

    // MARK: Session

    func testSessionRequestsTheOriginOnlyOnceAfterTheThresholdIsCrossed() {
        var session = WindowDragSession(threshold: 8)

        session.begin(at: .zero, candidate: nil)
        XCTAssertFalse(session.needsOriginResolution)
        session.move(to: CGPoint(x: 3, y: 0))
        XCTAssertFalse(session.needsOriginResolution)
        session.move(to: CGPoint(x: 9, y: 0))
        XCTAssertTrue(session.needsOriginResolution)

        session.markOriginRequested()
        XCTAssertFalse(session.needsOriginResolution)
        session.move(to: CGPoint(x: 30, y: 0))
        XCTAssertFalse(session.needsOriginResolution)
    }

    func testSessionAcceptsAnOriginResolvedWhileTheGestureRuns() {
        let candidate = makeCandidate()
        var session = WindowDragSession(threshold: 8)

        session.begin(at: .zero, candidate: nil)
        session.move(to: CGPoint(x: 9, y: 0))
        session.setOrigin(candidate)

        XCTAssertEqual(session.finish(isDropTarget: true), .accepted(candidate))
    }

    func testSessionIgnoresAnOriginBoundAfterTheGestureEnded() {
        var session = WindowDragSession(threshold: 8)

        session.begin(at: .zero, candidate: nil)
        session.move(to: CGPoint(x: 9, y: 0))
        XCTAssertNil(session.finish(isDropTarget: false))
        session.setOrigin(makeCandidate())

        XCTAssertNil(session.origin)
    }
}
