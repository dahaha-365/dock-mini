import Foundation

enum WindowCandidateResolver {
    static func topmostCandidate(
        at point: CGPoint,
        candidates: [WindowCandidate],
        excludingProcessID: Int32
    ) -> WindowCandidate? {
        guard let hitCandidate = candidates.first(where: { candidate in
            candidate.bounds.width > 0 &&
                candidate.bounds.height > 0 &&
                candidate.bounds.contains(point)
        }),
        hitCandidate.processIdentifier != excludingProcessID,
        !hitCandidate.bundleIdentifier.isEmpty,
        !hitCandidate.bundleIdentifier.hasPrefix("unknown.")
        else { return nil }
        return hitCandidate
    }

    /// Chooses the candidate whose on-screen bounds equal the Accessibility window frame at `point`.
    /// Overlay or helper windows (common in Chrome) can be topmost at the point without being the dragged window.
    static func candidate(
        matchingAccessibilityBounds accessibilityBounds: CGRect,
        at point: CGPoint,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        let matches = candidates.filter {
            $0.bounds.contains(point) && boundsMatch($0.bounds, accessibilityBounds)
        }
        return matches.count == 1 ? matches[0] : nil
    }

    static func isCurrent(_ candidate: WindowCandidate, among candidates: [WindowCandidate]) -> Bool {
        matchingRuntimeIdentity(of: candidate, among: candidates) != nil
    }

    static func matchingRuntimeIdentity(
        of candidate: WindowCandidate,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        let matches = candidates.filter { $0.matchesRuntimeIdentity(of: candidate) }
        guard matches.count == 1 else { return nil }
        return matches[0]
    }

    static func currentCandidate(
        for pinnedWindow: PinnedWindow,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        guard let windowID = pinnedWindow.runtimeWindowID,
              let processIdentifier = pinnedWindow.processIdentifier
        else { return nil }
        let identity = candidates.filter {
            $0.windowID == windowID &&
                $0.processIdentifier == processIdentifier &&
                $0.bundleIdentifier == pinnedWindow.bundleIdentifier
        }
        guard identity.count == 1 else { return nil }
        return identity[0]
    }

    static func uniqueCandidate(
        processIdentifier: Int32,
        bounds: CGRect,
        title: String?,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        let processCandidates = candidates.filter {
            $0.processIdentifier == processIdentifier
        }
        let boundsMatches = processCandidates.filter {
            boundsMatch($0.bounds, bounds)
        }
        if boundsMatches.count == 1 { return boundsMatches[0] }
        if boundsMatches.count > 1 {
            guard let title, !title.isEmpty else { return nil }
            let titledMatches = boundsMatches.filter { $0.title == title }
            return titledMatches.count == 1 ? titledMatches[0] : nil
        }
        guard let title, !title.isEmpty else { return nil }

        let titleMatches = processCandidates.filter { $0.title == title }
        guard titleMatches.count == 1 else { return nil }
        return titleMatches[0]
    }

    static func accessibilityHitMatches(
        _ candidate: WindowCandidate,
        processIdentifier: Int32,
        point: CGPoint,
        accessibilityBounds: CGRect,
        title: String?,
        among candidates: [WindowCandidate]
    ) -> Bool {
        guard candidate.processIdentifier == processIdentifier,
              candidate.bounds.contains(point)
        else { return false }

        let sameProcessWindowsAtPoint = candidates.filter {
            $0.processIdentifier == processIdentifier && $0.bounds.contains(point)
        }
        guard sameProcessWindowsAtPoint.contains(where: { $0.matchesRuntimeIdentity(of: candidate) }) else {
            return false
        }
        guard sameProcessWindowsAtPoint.count > 1 else { return true }

        let matchingBounds = sameProcessWindowsAtPoint.filter {
            boundsMatch($0.bounds, accessibilityBounds)
        }
        if matchingBounds.count == 1 {
            return matchingBounds[0].matchesRuntimeIdentity(of: candidate)
        }
        guard let title, !title.isEmpty else { return false }
        let matchingTitle = sameProcessWindowsAtPoint.filter { $0.title == title }
        return matchingTitle.count == 1 && matchingTitle[0].matchesRuntimeIdentity(of: candidate)
    }

    static func singleWindowAtPointMatches(
        _ candidate: WindowCandidate,
        processIdentifier: Int32,
        point: CGPoint,
        among candidates: [WindowCandidate]
    ) -> Bool {
        guard candidate.processIdentifier == processIdentifier,
              candidate.bounds.contains(point)
        else { return false }

        let windowsAtPoint = candidates.filter {
            $0.processIdentifier == processIdentifier && $0.bounds.contains(point)
        }
        return windowsAtPoint.count == 1 && windowsAtPoint[0].matchesRuntimeIdentity(of: candidate)
    }

    private static func boundsMatch(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) <= 3 &&
            abs(first.minY - second.minY) <= 3 &&
            abs(first.width - second.width) <= 6 &&
            abs(first.height - second.height) <= 6
    }
}
