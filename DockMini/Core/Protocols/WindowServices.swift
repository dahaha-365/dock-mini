import Foundation
import CoreGraphics

@MainActor
protocol WindowDiscovering {
    /// Every window of the session. Used to validate a pinned window before it is activated.
    func allSessionWindowCandidates() async throws -> [WindowCandidate]
    /// The window the application currently has in front (its focused or main window). The window list
    /// and the Accessibility attributes of the application are read off the main actor.
    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) async -> WindowCandidate?
    /// The window a drag started on. Enumerating the window list and messaging the application under
    /// the pointer must not run on the main thread, so this resolves off the main actor.
    func candidate(at point: CGPoint, excludingProcessID: Int32) async -> WindowCandidate?
    /// Whether the runtime window tuple is still current. The session window list is read off the main actor.
    func isCurrent(_ candidate: WindowCandidate) async -> Bool
    /// Whether a process with this identifier currently runs.
    func isProcessRunning(_ processIdentifier: Int32) -> Bool
    /// Title from Accessibility for the window at the candidate's frame, used when CoreGraphics hides titles.
    /// The Accessibility round trip is slow, so it runs off the main actor.
    func liveTitle(for candidate: WindowCandidate) async -> String?
    /// Moves the exact window back to where a drag started. Resolving the Accessibility window and
    /// animating it both message the owning application, so the whole restore runs off the main actor.
    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool
    /// One enumeration of the session's windows, shared by every pinned window in a refresh pass, plus
    /// the real windows of the requested apps. The enumeration and the Accessibility lookups that map app
    /// windows to real windows run off the main actor; this is the only entry point that reads the session
    /// for a refresh or a reattachment.
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) async -> WindowRefreshSnapshot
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

/// Observes a window drag and reports a validated drop to its owner.
///
/// The monitor never enumerates windows or messages another process inside the event-tap callback:
/// the window a drag started on is resolved once the drag crosses its movement threshold, and a drop
/// is completed afterwards. The owner validates the dropped window against the session and reports
/// `WindowPinResult.stale` when its runtime identity is gone.
@MainActor
protocol WindowDragMonitoring {
    func start(
        candidateAtPoint: @escaping (CGPoint) async -> WindowCandidate?,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) async -> WindowPinResult,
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
