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
            return disambiguate(boundsMatches, by: title)
        }
        guard let title, !title.isEmpty else { return nil }

        let titleMatches = processCandidates.filter { $0.title == title }
        if titleMatches.count == 1 { return titleMatches[0] }
        if titleMatches.count > 1 { return nil }
        return disambiguate(processCandidates, by: title)
    }

    /// The CoreGraphics window an Accessibility window belongs to.
    ///
    /// Bounds and titles normally agree. Under Stage Manager the window server reports the strip
    /// thumbnail's frame, and CoreGraphics can hide the title, so an Accessibility window that
    /// matches no CoreGraphics window directly is paired with its scaled-down presentation.
    static func addressableCandidate(
        processIdentifier: Int32,
        bounds: CGRect,
        title: String?,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        if let direct = uniqueCandidate(
            processIdentifier: processIdentifier,
            bounds: bounds,
            title: title,
            among: candidates
        ) {
            return direct
        }
        let processCandidates = candidates.filter { $0.processIdentifier == processIdentifier }
        return StageManagerPresentationResolver.match(
            for: AccessibilityWindowFrame(title: title, frame: bounds),
            among: processCandidates
        )
    }

    /// Picks the one window whose title matches the given title.
    ///
    /// The Accessibility title of a window can carry a suffix that the CoreGraphics title does not
    /// have, for example "Activity Monitor – All Processes". Such a title still belongs to the
    /// window whose title it contains.
    private static func disambiguate(_ candidates: [WindowCandidate], by title: String?) -> WindowCandidate? {
        guard let title, !title.isEmpty else { return nil }
        let containing = candidates.filter { candidate in
            guard let candidateTitle = candidate.title, !candidateTitle.isEmpty else { return false }
            return candidateTitle == title
                || title.contains(candidateTitle)
                || candidateTitle.contains(title)
        }
        return containing.count == 1 ? containing[0] : nil
    }

    /// The window that a pinned entry belongs to, when its runtime identity changed.
    ///
    /// An application can recreate its window, for example when it updates its content. The window
    /// then has a new identity, and the entry would ask the user to choose a window again. The
    /// window of the same application that still carries its title is the one the entry belongs to.
    static func reboundCandidate(
        for pinnedWindow: PinnedWindow,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        guard let processIdentifier = pinnedWindow.processIdentifier,
              let title = pinnedWindow.title,
              !title.isEmpty
        else { return nil }
        let sameProcess = candidates.filter {
            $0.processIdentifier == processIdentifier &&
                $0.bundleIdentifier == pinnedWindow.bundleIdentifier
        }
        let titled = sameProcess.filter { $0.title == title }
        if titled.count == 1 { return titled[0] }
        if titled.count > 1 { return nil }
        // The title of a window can change a little, for example when the application appends the
        // state of the window to it.
        let containing = sameProcess.filter {
            guard let candidateTitle = $0.title, !candidateTitle.isEmpty else { return false }
            return title.contains(candidateTitle) || candidateTitle.contains(title)
        }
        return containing.count == 1 ? containing[0] : nil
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

    static func boundsMatch(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) <= 3 &&
            abs(first.minY - second.minY) <= 3 &&
            abs(first.width - second.width) <= 6 &&
            abs(first.height - second.height) <= 6
    }
}
