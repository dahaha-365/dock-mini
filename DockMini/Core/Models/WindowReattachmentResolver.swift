import CoreGraphics
import Foundation

enum WindowReattachmentResolver {
    /// Windows smaller than this are helper, status or tooltip windows rather than user windows.
    static let minimumWindowSide: CGFloat = 100

    /// Real windows of the saved app, with windows in the foreground listed first.
    static func candidates(
        for savedItem: PersistedPinnedWindow,
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        Self.candidates(forBundleIdentifier: savedItem.bundleIdentifier, among: candidates)
    }

    /// Returns every real-sized window from an app for explicit user selection.
    /// Distinct windows may have identical bounds and must remain separate candidates.
    static func candidates(
        forBundleIdentifier bundleIdentifier: String,
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        foregroundFirst(candidates.filter {
            $0.bundleIdentifier == bundleIdentifier && isRealWindow($0)
        })
    }

    /// Keeps the candidates whose frames match an Accessibility standard window: the windows Mission Control lists.
    static func standardWindowCandidates(
        matching accessibilityFrames: [CGRect],
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        let orderedFrames = accessibilityFrames.enumerated().sorted { lhs, rhs in
            let lhsMatches = candidates.filter { WindowCandidateResolver.boundsMatch($0.bounds, lhs.element) }.count
            let rhsMatches = candidates.filter { WindowCandidateResolver.boundsMatch($0.bounds, rhs.element) }.count
            let lhsRank = lhsMatches == 0 ? Int.max : lhsMatches
            let rhsRank = rhsMatches == 0 ? Int.max : rhsMatches
            return lhsRank == rhsRank ? lhs.offset < rhs.offset : lhsRank < rhsRank
        }
        var availableCandidates = candidates
        var result: [WindowCandidate] = []

        for (_, frame) in orderedFrames {
            guard !availableCandidates.isEmpty else { break }
            let boundsMatches = availableCandidates.filter {
                WindowCandidateResolver.boundsMatch($0.bounds, frame)
            }
            let onScreenMatches = boundsMatches.filter(\.isOnScreen)
            let preferredCandidates = !onScreenMatches.isEmpty
                ? onScreenMatches
                : (!boundsMatches.isEmpty ? boundsMatches : availableCandidates)
            guard let match = preferredCandidates.min(by: {
                frameDistance($0.bounds, from: frame) < frameDistance($1.bounds, from: frame)
            }) else { continue }
            result.append(match)
            availableCandidates.removeAll { $0.matchesRuntimeIdentity(of: match) }
        }
        return foregroundFirst(result)
    }

    static func foregroundFirst(_ candidates: [WindowCandidate]) -> [WindowCandidate] {
        candidates.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.isOnScreen != rhs.element.isOnScreen {
                    return lhs.element.isOnScreen
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    static func isRealWindow(_ candidate: WindowCandidate) -> Bool {
        candidate.bounds.width >= minimumWindowSide && candidate.bounds.height >= minimumWindowSide
    }

    private static func frameDistance(_ candidate: CGRect, from accessibilityFrame: CGRect) -> CGFloat {
        abs(candidate.minX - accessibilityFrame.minX)
            + abs(candidate.minY - accessibilityFrame.minY)
            + abs(candidate.width - accessibilityFrame.width)
            + abs(candidate.height - accessibilityFrame.height)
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
