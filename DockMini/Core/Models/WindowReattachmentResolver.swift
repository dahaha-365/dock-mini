import Foundation

enum WindowReattachmentResolver {
    /// Windows smaller than this are helper, status or tooltip windows rather than user windows.
    static let minimumWindowSide: CGFloat = 100

    /// Real windows of the saved app, with windows in the foreground listed first.
    static func candidates(
        for savedItem: PersistedPinnedWindow,
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        candidates.enumerated()
            .filter { _, candidate in
                candidate.bundleIdentifier == savedItem.bundleIdentifier &&
                    candidate.bounds.width >= minimumWindowSide &&
                    candidate.bounds.height >= minimumWindowSide
            }
            .sorted { lhs, rhs in
                if lhs.element.isOnScreen != rhs.element.isOnScreen {
                    return lhs.element.isOnScreen
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    static func canReattach(
        _ candidate: WindowCandidate,
        to savedItem: PersistedPinnedWindow,
        among currentCandidates: [WindowCandidate]
    ) -> Bool {
        guard candidate.bundleIdentifier == savedItem.bundleIdentifier else { return false }
        return currentCandidates.filter { $0.matchesRuntimeIdentity(of: candidate) }.count == 1
    }
}
