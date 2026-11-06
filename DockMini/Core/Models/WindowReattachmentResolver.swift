import Foundation

enum WindowReattachmentResolver {
    static func candidates(
        for savedItem: PersistedPinnedWindow,
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        candidates.filter { $0.bundleIdentifier == savedItem.bundleIdentifier }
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
