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
        foregroundFirst(candidates.filter {
            $0.bundleIdentifier == savedItem.bundleIdentifier && isRealWindow($0)
        })
    }

    /// Keeps the candidates whose frames match an Accessibility standard window: the windows Mission Control lists.
    static func standardWindowCandidates(
        matching accessibilityFrames: [CGRect],
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        var result: [WindowCandidate] = []
        for frame in accessibilityFrames {
            var matches = candidates.filter { WindowCandidateResolver.boundsMatch($0.bounds, frame) }
            // Windows on other Spaces can share the exact frame of an on-screen window. The on-screen one is the
            // window the Accessibility frame refers to; without a single such window the frame stays ambiguous.
            if matches.count > 1 {
                matches = matches.filter(\.isOnScreen)
            }
            guard matches.count == 1, let match = matches.first,
                  !result.contains(where: { $0.windowID == match.windowID })
            else { continue }
            result.append(match)
        }
        return result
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

    static func canReattach(
        _ candidate: WindowCandidate,
        to savedItem: PersistedPinnedWindow,
        among currentCandidates: [WindowCandidate]
    ) -> Bool {
        guard candidate.bundleIdentifier == savedItem.bundleIdentifier else { return false }
        return currentCandidates.filter { $0.matchesRuntimeIdentity(of: candidate) }.count == 1
    }
}
