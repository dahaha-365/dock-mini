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
