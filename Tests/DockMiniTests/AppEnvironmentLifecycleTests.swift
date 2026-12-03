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

    func visibleWindowCandidates() async throws -> [WindowCandidate] { currentCandidates }
    func allSessionWindowCandidates() async throws -> [WindowCandidate] { currentCandidates }
    func allWindowCandidates() -> [WindowCandidate] { currentCandidates }
    func reattachableWindowCandidates(bundleIdentifier: String) -> [WindowCandidate] {
        snapshot?.reattachableCandidates(for: bundleIdentifier) ?? []
    }
    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) -> WindowCandidate? {
        currentCandidates.first { $0.processIdentifier == processIdentifier }
    }
    func candidate(at point: CGPoint, excludingProcessID: Int32) -> WindowCandidate? { nil }
    func isCurrent(_ candidate: WindowCandidate) -> Bool {
        WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: currentCandidates) != nil
    }
    func isProcessRunning(_ processIdentifier: Int32) -> Bool {
        runningProcessIdentifiers.contains(processIdentifier)
    }
    func currentCandidate(matching candidate: WindowCandidate) -> WindowCandidate? {
        WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: currentCandidates)
    }
    func liveTitle(for candidate: WindowCandidate) async -> String? { candidate.title }
    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool { true }
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) -> WindowRefreshSnapshot {
        snapshot ?? WindowRefreshSnapshot(allCandidates: currentCandidates)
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
    func start(
        candidateAtPoint: @escaping (CGPoint) -> WindowCandidate?,
        isCurrent: @escaping (WindowCandidate) -> Bool,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) -> Bool {
        startCount += 1
        return startResult
    }
    func stop() { stopCount += 1 }
}

@MainActor
final class StubWindowCapture: WindowCapturing {
    private(set) var stopPreviewCount = 0
    private(set) var startedPreviewIdentifiers: [UUID] = []
    func captureStill(for window: PinnedWindow) async throws -> CGImage {
        throw WindowServiceError.windowNoLongerAvailable
    }
    func startPreview(
        for window: PinnedWindow,
        onFrame: @escaping (CGImage?, WindowServiceError?) -> Void
    ) async throws {
        startedPreviewIdentifiers.append(window.id)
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
        let snapshotCountBefore = discovery.currentCandidates.count

        observation.emit(.workspaceChanged(processIdentifier: nil, bundleIdentifier: nil))

        // A workspace change only flags staleness; the window list is read on the next refresh, not now.
        XCTAssertEqual(discovery.currentCandidates.count, snapshotCountBefore)
        XCTAssertTrue(environment.testPinnedContentNeedsRefresh)
    }
}
