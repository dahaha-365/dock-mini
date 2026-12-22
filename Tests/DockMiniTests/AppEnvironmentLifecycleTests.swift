import CoreGraphics
import XCTest
@testable import DockMini

// MARK: - Test doubles

/// Deterministic in-memory window discovery, so orchestration can be tested without Accessibility
/// permission or a real window list.
@MainActor
final class StubWindowDiscovery: WindowDiscovering {
    var runningProcessIdentifiers: Set<Int32> = []
    var runningBundleIdentifiers: Set<String> = []
    var currentCandidates: [WindowCandidate] = []
    var snapshot: WindowRefreshSnapshot?
    /// Simulated latency of the shared window snapshot, so overlapping passes can be observed.
    var snapshotDelay: Duration = .zero
    private(set) var isCurrentCallCount = 0
    private(set) var snapshotCallCount = 0

    func allSessionWindowCandidates() async throws -> [WindowCandidate] { currentCandidates }
    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) async -> WindowCandidate? {
        currentCandidates.first { $0.processIdentifier == processIdentifier }
    }
    func candidate(at point: CGPoint, excludingProcessID: Int32) async -> WindowCandidate? { nil }
    func isCurrent(_ candidate: WindowCandidate) async -> Bool {
        isCurrentCallCount += 1
        return WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: currentCandidates) != nil
    }
    func isProcessRunning(_ processIdentifier: Int32) -> Bool {
        runningProcessIdentifiers.contains(processIdentifier)
    }
    func liveTitle(for candidate: WindowCandidate) async -> String? { candidate.title }
    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool { true }
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) async -> WindowRefreshSnapshot {
        snapshotCallCount += 1
        if snapshotDelay > .zero {
            try? await Task.sleep(for: snapshotDelay)
        }
        return snapshot ?? WindowRefreshSnapshot(allCandidates: currentCandidates)
    }
    func isApplicationRunning(bundleIdentifier: String) -> Bool {
        runningBundleIdentifiers.contains(bundleIdentifier)
    }
}

@MainActor
final class StubWindowActivation: WindowActivating {
    private(set) var activatedIdentifiers: [UUID] = []
    var errorToThrow: Error?
    func activate(_ window: PinnedWindow) async throws {
        activatedIdentifiers.append(window.id)
        if let errorToThrow { throw errorToThrow }
    }
}

@MainActor
final class StubDragMonitor: WindowDragMonitoring {
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var startResult = true
    private(set) var candidateAtPoint: ((CGPoint) async -> WindowCandidate?)?
    private(set) var onDrop: ((WindowCandidate, CGPoint) async -> WindowPinResult)?
    func start(
        candidateAtPoint: @escaping (CGPoint) async -> WindowCandidate?,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) async -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) -> Bool {
        startCount += 1
        self.candidateAtPoint = candidateAtPoint
        self.onDrop = onDrop
        return startResult
    }
    func stop() { stopCount += 1 }
}

@MainActor
final class StubWindowCapture: WindowCapturing {
    private(set) var stopPreviewCount = 0
    private(set) var startedPreviewIdentifiers: [UUID] = []
    private(set) var captureStillCount = 0
    /// The image a still capture returns; a capture without one fails with `stillError`.
    var stillImage: CGImage?
    var stillError: WindowServiceError = .windowNoLongerAvailable
    /// The failure a live preview start reports; nil starts the preview without delivering a frame.
    var startPreviewError: WindowServiceError?

    func captureStill(for window: PinnedWindow) async throws -> CGImage {
        captureStillCount += 1
        guard let stillImage else { throw stillError }
        return stillImage
    }

    func startPreview(
        for window: PinnedWindow,
        onFrame: @escaping (CGImage?, WindowServiceError?) -> Void
    ) async throws {
        startedPreviewIdentifiers.append(window.id)
        if let startPreviewError { throw startPreviewError }
    }

    func stopPreview() async { stopPreviewCount += 1 }
}

@MainActor
final class StubWindowObservation: WindowObserving {
    private(set) var started = false
    private(set) var stopped = false
    private var onChange: ((WindowLifecycleEvent) -> Void)?
    func start(onChange: @escaping (WindowLifecycleEvent) -> Void) {
        started = true
        self.onChange = onChange
    }
    func stop() { stopped = true }
    /// Test hook to deliver a lifecycle event the way the real workspace observer would.
    func emit(_ event: WindowLifecycleEvent) { onChange?(event) }
}

@MainActor
final class StubPermissionManager: PermissionManaging {
    var onSettingsOpenFailed: ((PrivacySettingsPane) -> Void)?
    var inputMonitoring = true
    var accessibility = true
    var screenRecording = true
    func accessibilityAuthorized() -> Bool { accessibility }
    func requestAccessibilityAccess() -> Bool { accessibility }
    func openAccessibilitySettings() {}
    func inputMonitoringAuthorized() -> Bool { inputMonitoring }
    func requestInputMonitoringAccess() -> Bool { inputMonitoring }
    func openInputMonitoringSettings() {}
    func screenRecordingAuthorized() -> Bool { screenRecording }
    func requestScreenRecordingAccess() -> Bool { screenRecording }
    func openScreenRecordingSettings() {}
}

@MainActor
final class StubLaunchAtLogin: LaunchAtLoginManaging {
    var state: LaunchAtLoginState = .disabled
    func setEnabled(_ enabled: Bool) throws {}
    func openLoginItemsSettings() {}
}

// MARK: - Tests

@MainActor
final class AppEnvironmentLifecycleTests: XCTestCase {
    private func makePinnedWindow(processIdentifier: Int32 = 42) -> PinnedWindow {
        var window = PinnedWindow(candidate: WindowCandidate(
            windowID: 1,
            processIdentifier: processIdentifier,
            bundleIdentifier: "com.example.app",
            title: "Window",
            ownerName: "Example",
            bounds: CGRect(x: 0, y: 0, width: 200, height: 200)
        ))
        window.availability = .available
        return window
    }

    private func makeCandidate(
        windowID: UInt32 = 1,
        processIdentifier: Int32 = 42,
        title: String = "Window",
        bounds: CGRect = CGRect(x: 0, y: 0, width: 200, height: 200)
    ) -> WindowCandidate {
        WindowCandidate(
            windowID: windowID,
            processIdentifier: processIdentifier,
            bundleIdentifier: "com.example.app",
            title: title,
            ownerName: "Example",
            bounds: bounds
        )
    }

    private func makeRestoredWindow() -> PinnedWindow {
        PinnedWindow(restored: PersistedPinnedWindow(
            id: UUID(),
            bundleIdentifier: "com.example.app",
            displayLabel: "Example",
            createdAt: .now
        ))
    }

    private func makeSnapshot(
        all: [WindowCandidate],
        reattachable: [WindowCandidate] = []
    ) -> WindowRefreshSnapshot {
        var snapshot = WindowRefreshSnapshot(allCandidates: all)
        snapshot.reattachableByBundleIdentifier["com.example.app"] = reattachable
        return snapshot
    }

    private func makeEnvironment(
        discovery: StubWindowDiscovery,
        dragMonitor: StubDragMonitor? = nil,
        capture: StubWindowCapture? = nil
    ) -> AppEnvironment {
        AppEnvironment(
            windowDiscovery: discovery,
            windowActivation: StubWindowActivation(),
            dragMonitor: dragMonitor ?? StubDragMonitor(),
            windowCapture: capture ?? StubWindowCapture(),
            windowObservation: StubWindowObservation(),
            permissionManager: StubPermissionManager(),
            launchAtLogin: StubLaunchAtLogin()
        )
    }

    /// Lets the environment's main-actor tasks run until the condition holds.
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
        XCTFail("Timed out waiting for the environment to settle", file: file, line: line)
    }

    private func makeDropEnvironment(
        discovery: StubWindowDiscovery,
        dragMonitor: StubDragMonitor
    ) -> AppEnvironment {
        let environment = makeEnvironment(discovery: discovery, dragMonitor: dragMonitor)
        environment.startWindowPinning()
        return environment
    }

    private func isPinned(_ result: WindowPinResult?) -> Bool {
        if case .pinned = result { return true }
        return false
    }

    // MARK: Lifecycle

    func testProcessTerminationClearsRuntimeIdentityAndMarksReattachment() {
        let discovery = StubWindowDiscovery()
        let observation = StubWindowObservation()
        let environment = AppEnvironment(
            windowDiscovery: discovery,
            windowActivation: StubWindowActivation(),
            dragMonitor: StubDragMonitor(),
            windowCapture: StubWindowCapture(),
            windowObservation: observation,
            permissionManager: StubPermissionManager(),
            launchAtLogin: StubLaunchAtLogin()
        )
        // Seed an active entry bound to process 42 through the pinning entry point's underlying state.
        let window = makePinnedWindow(processIdentifier: 42)
        environment.startWindowPinning()
        guard observation.started else {
            return XCTFail("Window observation should start once permissions are granted")
        }
        // Inject a live pinned window directly for deterministic orchestration coverage.
        environment.testSeedPinnedWindows([window])
        XCTAssertEqual(environment.pinnedWindows.first?.processIdentifier, 42)

        observation.emit(.processTerminated(processIdentifier: 42, bundleIdentifier: "com.example.app"))

        XCTAssertEqual(environment.pinnedWindows.first?.processIdentifier, nil)
        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, nil)
        XCTAssertEqual(environment.pinnedWindows.first?.availability, .needsReattachment)
    }

    func testWorkspaceChangeMarksContentStaleWithoutEnumerating() {
        let discovery = StubWindowDiscovery()
        let observation = StubWindowObservation()
        let environment = AppEnvironment(
            windowDiscovery: discovery,
            windowObservation: observation,
            permissionManager: StubPermissionManager(),
            launchAtLogin: StubLaunchAtLogin()
        )
        environment.startWindowPinning()
        let snapshotCountBefore = discovery.snapshotCallCount

        observation.emit(.workspaceChanged(processIdentifier: nil, bundleIdentifier: nil))

        // A workspace change only flags staleness; the window list is read on the next refresh, not now.
        XCTAssertEqual(discovery.snapshotCallCount, snapshotCountBefore)
        XCTAssertTrue(environment.testPinnedContentNeedsRefresh)
    }

    // MARK: Drop path

    func testDropPinsTheWindowAfterOneValidation() async {
        let discovery = StubWindowDiscovery()
        let dragMonitor = StubDragMonitor()
        let environment = makeDropEnvironment(discovery: discovery, dragMonitor: dragMonitor)
        let candidate = makeCandidate()
        discovery.currentCandidates = [candidate]

        let result = await dragMonitor.onDrop?(candidate, CGPoint(x: 10, y: 10))

        XCTAssertTrue(isPinned(result))
        XCTAssertEqual(environment.pinnedWindows.count, 1)
        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, candidate.windowID)
        XCTAssertEqual(discovery.isCurrentCallCount, 1, "The drop validates the window once and pins from that result")
    }

    func testStaleDropDoesNotPinTheWindow() async {
        let discovery = StubWindowDiscovery()
        let dragMonitor = StubDragMonitor()
        let environment = makeDropEnvironment(discovery: discovery, dragMonitor: dragMonitor)
        let candidate = makeCandidate()
        discovery.currentCandidates = []

        let result = await dragMonitor.onDrop?(candidate, CGPoint(x: 10, y: 10))

        XCTAssertFalse(isPinned(result))
        XCTAssertTrue(environment.pinnedWindows.isEmpty)
    }

    func testDropOfAnAlreadyPinnedWindowIsRejected() async {
        let discovery = StubWindowDiscovery()
        let dragMonitor = StubDragMonitor()
        let environment = makeDropEnvironment(discovery: discovery, dragMonitor: dragMonitor)
        let candidate = makeCandidate()
        discovery.currentCandidates = [candidate]

        _ = await dragMonitor.onDrop?(candidate, CGPoint(x: 10, y: 10))
        let result = await dragMonitor.onDrop?(candidate, CGPoint(x: 10, y: 10))

        XCTAssertFalse(isPinned(result))
        XCTAssertEqual(environment.pinnedWindows.count, 1)
    }

    // MARK: Refresh pass

    func testRefreshUpdatesTitleAndBoundsFromOneSnapshot() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        environment.testSeedPinnedWindows([makePinnedWindow()])
        discovery.runningProcessIdentifiers = [42]
        let renamed = makeCandidate(title: "Renamed", bounds: CGRect(x: 10, y: 10, width: 300, height: 250))
        discovery.currentCandidates = [renamed]

        environment.refreshPinnedContent(force: true)
        await waitUntil { environment.pinnedWindows.first?.title == "Renamed" }

        XCTAssertEqual(environment.pinnedWindows.first?.bounds, renamed.bounds)
        XCTAssertEqual(discovery.snapshotCallCount, 1, "One pass reads the window list once")
    }

    func testRefreshRestoresAnUnavailableEntryWhenItsWindowIsCurrentAgain() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        var window = makePinnedWindow()
        window.availability = .windowUnavailable
        environment.testSeedPinnedWindows([window])
        discovery.runningProcessIdentifiers = [42]
        discovery.currentCandidates = [makeCandidate()]

        environment.refreshPinnedContent(force: true)
        await waitUntil { environment.pinnedWindows.first?.availability == .available }

        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, 1)
    }

    func testRefreshRebindsAnUnavailableEntryToTheWindowThatKeepsItsTitle() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        var window = makePinnedWindow()
        window.availability = .windowUnavailable
        environment.testSeedPinnedWindows([window])
        discovery.runningProcessIdentifiers = [42]
        // The application recreated the window: a new window ID, the same title.
        discovery.currentCandidates = [makeCandidate(windowID: 2)]

        environment.refreshPinnedContent(force: true)
        await waitUntil { environment.pinnedWindows.first?.runtimeWindowID == 2 }

        XCTAssertEqual(environment.pinnedWindows.first?.availability, .available)
    }

    func testRefreshKeepsAnUnavailableEntryWhenItsWindowIsGone() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        var window = makePinnedWindow()
        window.availability = .windowUnavailable
        environment.testSeedPinnedWindows([window])
        discovery.runningProcessIdentifiers = [42]
        // The application shows another window; it does not carry the title of the entry.
        discovery.currentCandidates = [makeCandidate(windowID: 2, title: "Other")]

        environment.refreshPinnedContent(force: true)
        await waitUntil { discovery.snapshotCallCount == 1 }

        XCTAssertEqual(environment.pinnedWindows.first?.availability, .windowUnavailable)
        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, 1, "An unrelated window is never bound silently")
    }

    // MARK: Retry and reattachment

    func testRetryOffersTheWindowChooserWhenTheWindowIsGone() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        var window = makePinnedWindow()
        window.availability = .windowUnavailable
        environment.testSeedPinnedWindows([window])
        discovery.runningProcessIdentifiers = [42]
        let replacement = makeCandidate(windowID: 2, title: "Other")
        discovery.currentCandidates = [replacement]
        discovery.snapshot = makeSnapshot(all: [replacement], reattachable: [replacement])
        var offered: [WindowCandidate] = []
        environment.chooseWindow = { candidates, _, _ in
            offered = candidates
            return candidates.first
        }

        environment.retryPinnedWindow(id: window.id)
        await waitUntil { environment.pinnedWindows.first?.runtimeWindowID == 2 }

        XCTAssertEqual(offered, [replacement])
        XCTAssertEqual(environment.pinnedWindows.first?.availability, .available)
    }

    func testChoosingAWindowRebindsARestoredEntry() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        let restored = makeRestoredWindow()
        environment.testSeedPinnedWindows([restored])
        let candidate = makeCandidate(windowID: 7)
        discovery.currentCandidates = [candidate]
        discovery.snapshot = makeSnapshot(all: [candidate], reattachable: [candidate])
        environment.chooseWindow = { candidates, _, _ in candidates.first }

        environment.beginReattachment(id: restored.id)
        await waitUntil { environment.pinnedWindows.first?.availability == .available }

        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, 7)
    }

    func testAutomaticReattachmentBindsARestoredEntryAfterTheSnapshot() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        environment.testSeedPinnedWindows([makeRestoredWindow()])
        let candidate = makeCandidate(windowID: 5)
        discovery.currentCandidates = [candidate]
        discovery.snapshot = makeSnapshot(all: [candidate], reattachable: [candidate])

        environment.autoReattachSavedWindows()
        await waitUntil { environment.pinnedWindows.first?.availability == .available }

        XCTAssertEqual(environment.pinnedWindows.first?.runtimeWindowID, 5)
    }

    // MARK: Live preview of a window that is not on screen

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

    /// A window that is not on screen produces no live frames, but its last content can still be
    /// captured as a still, so the preview shows that image instead of only reporting a failure.
    func testLivePreviewOfAWindowThatIsNotOnScreenShowsItsLastContent() async throws {
        let capture = StubWindowCapture()
        capture.startPreviewError = .windowNotVisible
        capture.stillImage = try makeImage()
        let environment = makeEnvironment(discovery: StubWindowDiscovery(), capture: capture)
        var delivered: (image: CGImage?, error: WindowServiceError?)?

        environment.dockController.onPreviewWindow?(makePinnedWindow()) { image, error in
            delivered = (image, error)
        }
        await waitUntil { delivered != nil }

        XCTAssertNotNil(delivered?.image, "The last content of the window is shown as a still")
        XCTAssertEqual(delivered?.error, .windowNotVisible, "The panel is told the window is not on screen")
    }

    func testLivePreviewKeepsTheNotOnScreenMessageWhenNoStillCanBeCaptured() async {
        let capture = StubWindowCapture()
        capture.startPreviewError = .windowNotVisible
        capture.stillError = .windowNoLongerAvailable
        let environment = makeEnvironment(discovery: StubWindowDiscovery(), capture: capture)
        var delivered: (image: CGImage?, error: WindowServiceError?)?

        environment.dockController.onPreviewWindow?(makePinnedWindow()) { image, error in
            delivered = (image, error)
        }
        await waitUntil { delivered != nil }

        XCTAssertNil(delivered?.image)
        XCTAssertEqual(delivered?.error, .windowNotVisible)
    }

    func testLivePreviewDoesNotCaptureAStillForAnotherFailure() async {
        let capture = StubWindowCapture()
        capture.startPreviewError = .windowNoLongerAvailable
        let environment = makeEnvironment(discovery: StubWindowDiscovery(), capture: capture)
        var delivered: (image: CGImage?, error: WindowServiceError?)?

        environment.dockController.onPreviewWindow?(makePinnedWindow()) { image, error in
            delivered = (image, error)
        }
        await waitUntil { delivered != nil }

        XCTAssertNil(delivered?.image)
        XCTAssertEqual(delivered?.error, .windowNoLongerAvailable)
        XCTAssertEqual(capture.captureStillCount, 0, "Only a window that is not on screen falls back to a still")
    }

    func testAutomaticReattachmentSkipsASecondPassWhileOneIsRunning() async {
        let discovery = StubWindowDiscovery()
        let environment = makeEnvironment(discovery: discovery)
        environment.testSeedPinnedWindows([makeRestoredWindow()])
        let candidate = makeCandidate(windowID: 5)
        discovery.currentCandidates = [candidate]
        discovery.snapshot = makeSnapshot(all: [candidate], reattachable: [candidate])
        discovery.snapshotDelay = .milliseconds(100)

        environment.autoReattachSavedWindows()
        environment.autoReattachSavedWindows()
        await waitUntil { environment.pinnedWindows.first?.availability == .available }

        XCTAssertEqual(discovery.snapshotCallCount, 1, "A pass that is already running serves the second request")
    }
}
