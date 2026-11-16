import Foundation

enum WindowPinResult: Sendable {
    case pinned
    case alreadyPinned
    case stale
}

enum WindowPinResultResolver {
    /// A runtime window is bound to at most one pinned entry; this triple is the binding identity.
    static func isPinned(_ candidate: WindowCandidate, among pinnedWindows: [PinnedWindow]) -> Bool {
        pinnedWindows.contains {
            $0.runtimeWindowID == candidate.windowID &&
                $0.processIdentifier == candidate.processIdentifier &&
                $0.bundleIdentifier == candidate.bundleIdentifier
        }
    }

    static func resolve(
        _ candidate: WindowCandidate,
        against pinnedWindows: [PinnedWindow],
        isCurrent: Bool
    ) -> WindowPinResult {
        guard isCurrent else { return .stale }
        return isPinned(candidate, among: pinnedWindows) ? .alreadyPinned : .pinned
    }
}
