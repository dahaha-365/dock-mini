import Foundation

enum WindowPinResult: Sendable {
    case pinned
    case alreadyPinned
    case stale
}

enum WindowPinResultResolver {
    static func resolve(
        _ candidate: WindowCandidate,
        against pinnedWindows: [PinnedWindow],
        isCurrent: Bool
    ) -> WindowPinResult {
        guard isCurrent else { return .stale }
        let isAlreadyPinned = pinnedWindows.contains {
            $0.runtimeWindowID == candidate.windowID &&
                $0.processIdentifier == candidate.processIdentifier &&
                $0.bundleIdentifier == candidate.bundleIdentifier
        }
        return isAlreadyPinned ? .alreadyPinned : .pinned
    }
}
