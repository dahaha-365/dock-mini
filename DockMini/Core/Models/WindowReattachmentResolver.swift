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

    /// The windows of one process that can be bound to an entry again.
    ///
    /// - Parameter accessibilityWindows: The Accessibility standard windows the application reports,
    ///   or `nil` when Accessibility is unavailable. An empty list means the application exposes no
    ///   standard window at all: its remaining CoreGraphics windows are background or stale surfaces
    ///   that cannot be raised when clicked later, so none of them is offered.
    static func reattachmentCandidates(
        among processWindows: [WindowCandidate],
        accessibilityWindows: [AccessibilityWindowFrame]?
    ) -> [WindowCandidate] {
        guard let accessibilityWindows else {
            return foregroundFirst(processWindows.filter(isRealWindow))
        }
        guard !accessibilityWindows.isEmpty else { return [] }
        return standardWindowCandidates(matching: accessibilityWindows, among: processWindows)
    }

    /// Keeps the candidates whose frames match an Accessibility standard window: the windows Mission Control lists.
    static func standardWindowCandidates(
        matching accessibilityFrames: [CGRect],
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        standardWindowCandidates(
            matching: accessibilityFrames.map { AccessibilityWindowFrame(title: nil, frame: $0) },
            among: candidates
        )
    }

    /// Keeps the candidates that represent an Accessibility standard window.
    ///
    /// A candidate whose bounds agree with the Accessibility frame is matched directly. Under Stage
    /// Manager the window server reports the strip thumbnail instead of the window's own frame, so
    /// an unmatched Accessibility window is paired with its scaled-down presentation.
    static func standardWindowCandidates(
        matching accessibilityWindows: [AccessibilityWindowFrame],
        among candidates: [WindowCandidate]
    ) -> [WindowCandidate] {
        let realCandidates = candidates.filter(isRealWindow)
        let orderedWindows = accessibilityWindows.enumerated().sorted { lhs, rhs in
            let lhsMatches = realCandidates.filter { WindowCandidateResolver.boundsMatch($0.bounds, lhs.element.frame) }.count
            let rhsMatches = realCandidates.filter { WindowCandidateResolver.boundsMatch($0.bounds, rhs.element.frame) }.count
            let lhsRank = lhsMatches == 0 ? Int.max : lhsMatches
            let rhsRank = rhsMatches == 0 ? Int.max : rhsMatches
            return lhsRank == rhsRank ? lhs.offset < rhs.offset : lhsRank < rhsRank
        }
        var availableCandidates = realCandidates
        var result: [WindowCandidate] = []
        var unmatchedWindows: [AccessibilityWindowFrame] = []

        for (_, window) in orderedWindows {
            let frame = window.frame
            guard !availableCandidates.isEmpty else {
                unmatchedWindows.append(window)
                continue
            }
            let boundsMatches = availableCandidates.filter {
                WindowCandidateResolver.boundsMatch($0.bounds, frame)
            }
            let onScreenMatches = boundsMatches.filter(\.isOnScreen)
            if !boundsMatches.isEmpty {
                let preferredCandidates = !onScreenMatches.isEmpty ? onScreenMatches : boundsMatches
                if let match = preferredCandidates.min(by: {
                    frameDistance($0.bounds, from: frame) < frameDistance($1.bounds, from: frame)
                }) {
                    result.append(match)
                    availableCandidates.removeAll { $0.matchesRuntimeIdentity(of: match) }
                }
                continue
            }
            // No candidate is within the strict bounds tolerance. Accessibility and CoreGraphics can
            // report genuinely different geometry for the same window, so fall back to the nearest
            // remaining window — but only while it is geometrically close. An arbitrary window far from
            // this frame belongs to a later frame and must not be stolen by a greedy assignment.
            guard let nearest = availableCandidates.min(by: {
                frameDistance($0.bounds, from: frame) < frameDistance($1.bounds, from: frame)
            }), isReasonableProxy(nearest.bounds, for: frame) else {
                unmatchedWindows.append(window)
                continue
            }
            result.append(nearest)
            availableCandidates.removeAll { $0.matchesRuntimeIdentity(of: nearest) }
        }

        // Stage Manager presents a window in the strip as a scaled-down thumbnail. Pair each
        // Accessibility window that matched no real window with its presentation; a real window that
        // already matched keeps its place.
        var presentationCandidates = candidates.filter(\.isOnScreen)
        for matched in result {
            presentationCandidates.removeAll { $0.matchesRuntimeIdentity(of: matched) }
        }
        for window in unmatchedWindows {
            guard let presentation = StageManagerPresentationResolver.match(
                for: window,
                among: presentationCandidates
            ) else { continue }
            result.append(presentation)
            presentationCandidates.removeAll { $0.matchesRuntimeIdentity(of: presentation) }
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

    /// Whether a candidate whose frame is outside the strict `boundsMatch` tolerance is still a
    /// plausible proxy for an Accessibility frame, rather than a window belonging to another frame.
    ///
    /// Accessibility and CoreGeometry can disagree on the same window's geometry by a modest margin,
    /// so the combined origin/size drift is allowed up to a fraction of the Accessibility frame's
    /// perimeter. A candidate far outside that margin is left in the pool for a later frame.
    private static func isReasonableProxy(_ candidate: CGRect, for accessibilityFrame: CGRect) -> Bool {
        let perimeter = max(accessibilityFrame.width + accessibilityFrame.height, 1)
        return frameDistance(candidate, from: accessibilityFrame) <= perimeter * 0.25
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
