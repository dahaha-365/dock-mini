import Foundation

/// One shared view of the session's windows.
///
/// Enumerating windows is expensive: a full `CGWindowListCopyWindowInfo` pass costs tens of
/// milliseconds and creates a candidate object for every window on the system. A refresh pass
/// therefore takes one snapshot and matches every pinned window against it, instead of
/// enumerating once per pinned window.
struct WindowRefreshSnapshot {
    /// Every window known to the session, used to match pinned windows by runtime identity.
    var allCandidates: [WindowCandidate] = []
    /// Real windows per app, used to re-bind saved entries to a window again.
    var reattachableByBundleIdentifier: [String: [WindowCandidate]] = [:]

    func reattachableCandidates(for bundleIdentifier: String) -> [WindowCandidate] {
        reattachableByBundleIdentifier[bundleIdentifier] ?? []
    }

    /// Whether the pinned window is still present in the session.
    func contains(_ candidate: WindowCandidate) -> Bool {
        WindowCandidateResolver.isCurrent(candidate, among: allCandidates)
    }
}

/// Decides when a pinned-content refresh is worth running.
///
/// The dock panel and the menu bar ask for a refresh as they open, so the content is current when
/// the user looks at it. Repeated openings inside the minimum interval reuse the last pass instead
/// of enumerating the window list again.
enum PinnedContentRefreshPolicy {
    /// Shortest interval between two passes when nothing invalidated the content in between.
    static let minimumInterval: TimeInterval = 1

    static func shouldRefresh(isStale: Bool, lastRefresh: Date?, now: Date) -> Bool {
        if isStale { return true }
        guard let lastRefresh else { return true }
        return now.timeIntervalSince(lastRefresh) >= minimumInterval
    }
}
