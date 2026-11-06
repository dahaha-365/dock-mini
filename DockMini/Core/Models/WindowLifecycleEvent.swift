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

enum WindowLifecycleRefreshPolicy {
    static func shouldRevalidate(
        pinnedProcessIdentifier: Int32?,
        pinnedBundleIdentifier: String,
        eventProcessIdentifier: Int32?,
        eventBundleIdentifier: String?
    ) -> Bool {
        guard eventProcessIdentifier != nil || eventBundleIdentifier != nil else { return true }
        let processMatches = eventProcessIdentifier.map { pinnedProcessIdentifier == $0 } ?? false
        let bundleMatches = eventBundleIdentifier.map { pinnedBundleIdentifier == $0 } ?? false
        return processMatches || bundleMatches
    }
}
