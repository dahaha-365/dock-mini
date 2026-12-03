import Foundation

enum WindowLifecycleEvent: Sendable {
    case processTerminated(processIdentifier: Int32, bundleIdentifier: String?)
    case workspaceChanged(processIdentifier: Int32?, bundleIdentifier: String?)
}

enum PinnedWindowAvailability: Equatable, Sendable {
    case available
    case ownerTerminated
    case windowUnavailable
    case needsReattachment

    /// Whether the entry waits for a window of its application.
    ///
    /// The window the entry referred to is gone, and the application has to show a window again
    /// before the entry can be bound to it. An entry whose application was closed is in the same
    /// state: the application may run again and show its window.
    var needsWindowBinding: Bool {
        self == .needsReattachment || self == .ownerTerminated
    }
}

enum PinnedWindowAvailabilityResolver {
    static func resolve(isProcessRunning: Bool, isWindowCurrent: Bool) -> PinnedWindowAvailability {
        guard isProcessRunning else { return .ownerTerminated }
        return isWindowCurrent ? .available : .windowUnavailable
    }
}

/// Decides which active preview must stop when a process terminates.
///
/// The entries of the terminating process have their runtime identity cleared while the
/// termination is handled, so the decision has to be made from the entries captured *before* that
/// clearing and compared against the preview that is on screen. Evaluating it after the process
/// identifiers were nil-ed out would always return false, leaving the capture session running.
enum TerminatedPreviewPolicy {
    static func shouldStopPreview(
        terminatedProcessIdentifier: Int32,
        entries: [PinnedWindow],
        activePreviewID: UUID?
    ) -> Bool {
        guard let activePreviewID else { return false }
        return entries.contains { entry in
            entry.id == activePreviewID && entry.processIdentifier == terminatedProcessIdentifier
        }
    }
}
