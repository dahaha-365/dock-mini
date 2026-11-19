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
}

enum PinnedWindowAvailabilityResolver {
    static func resolve(isProcessRunning: Bool, isWindowCurrent: Bool) -> PinnedWindowAvailability {
        guard isProcessRunning else { return .ownerTerminated }
        return isWindowCurrent ? .available : .windowUnavailable
    }
}
