import Foundation
import CoreGraphics

@MainActor
protocol WindowDiscovering {
    func visibleWindowCandidates() async throws -> [WindowCandidate]
    func allSessionWindowCandidates() async throws -> [WindowCandidate]
    /// Every session window from one synchronous enumeration. Used by the global-shortcut pin path
    /// and the refresh snapshot, which share the result instead of enumerating again.
    func allWindowCandidates() -> [WindowCandidate]
    /// The real, distinct windows of one application that can be offered for reattachment.
    func reattachableWindowCandidates(bundleIdentifier: String) -> [WindowCandidate]
    /// The window the application currently has in front (its focused or main window).
    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) -> WindowCandidate?
    func candidate(at point: CGPoint, excludingProcessID: Int32) -> WindowCandidate?
    func isCurrent(_ candidate: WindowCandidate) -> Bool
    /// Whether a process with this identifier currently runs.
    func isProcessRunning(_ processIdentifier: Int32) -> Bool
    /// The live window with the same runtime identity (window ID, process, app), carrying its current title and bounds.
    func currentCandidate(matching candidate: WindowCandidate) -> WindowCandidate?
    /// Title from Accessibility for the window at the candidate's frame, used when CoreGraphics hides titles.
    /// The Accessibility round trip is slow, so it runs off the main actor.
    func liveTitle(for candidate: WindowCandidate) async -> String?
    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool
    /// One enumeration of the session's windows, shared by every pinned window in a refresh pass.
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) -> WindowRefreshSnapshot
    /// Whether an application of the given bundle identifier runs, also when it shows no window yet.
    func isApplicationRunning(bundleIdentifier: String) -> Bool
}

@MainActor
protocol WindowActivating {
    func activate(_ window: PinnedWindow) async throws
}

@MainActor
protocol WindowObserving {
    func start(onChange: @escaping (WindowLifecycleEvent) -> Void)
    func stop()
}

@MainActor
protocol WindowCapturing {
    func captureStill(for window: PinnedWindow) async throws -> CGImage
    func startPreview(
        for window: PinnedWindow,
        onFrame: @escaping (CGImage?, WindowServiceError?) -> Void
    ) async throws
    func stopPreview() async
}

@MainActor
protocol WindowDragMonitoring {
    func start(
        candidateAtPoint: @escaping (CGPoint) -> WindowCandidate?,
        isCurrent: @escaping (WindowCandidate) -> Bool,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) -> Bool
    func stop()
}

@MainActor
protocol PermissionManaging {
    var onSettingsOpenFailed: ((PrivacySettingsPane) -> Void)? { get set }
    func accessibilityAuthorized() -> Bool
    func requestAccessibilityAccess() -> Bool
    func openAccessibilitySettings()
    func inputMonitoringAuthorized() -> Bool
    func requestInputMonitoringAccess() -> Bool
    func openInputMonitoringSettings()
    func screenRecordingAuthorized() -> Bool
    func requestScreenRecordingAccess() -> Bool
    func openScreenRecordingSettings()
}
