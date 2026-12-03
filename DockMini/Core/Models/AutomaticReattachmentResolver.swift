import Foundation

/// Decides whether an entry whose application was restarted can be bound to a window again
/// without asking the user.
///
/// A restarted application creates a new window: the window ID and the process of the pinned
/// window are gone, and the entry cannot be matched by its runtime identity any more. The
/// application shows its window again, so the entry can follow it, as long as the choice is
/// unambiguous. When several windows remain, the user chooses one.
///
/// The rules are ordered from the strongest signal to the weakest one:
///
/// 1. the window that still carries the title of the entry;
/// 2. the only window of the application that is on screen, while the other windows of the
///    application are hidden, for example a background tab window;
/// 3. the only real window of the application, also when it sits on another Space.
enum AutomaticReattachmentResolver {
    /// The window an entry can take again, or `nil` when the choice is ambiguous.
    ///
    /// - Parameters:
    ///   - title: The title the entry carried when it was pinned. It is `nil` when the title of
    ///     the window was never known.
    ///   - appWindows: Every real window of the application, used to match the title.
    ///   - eligible: The windows of the application that are offered to the user for a manual
    ///     choice. They are the windows the application really shows.
    static func automaticCandidate(
        title: String?,
        appWindows: [WindowCandidate],
        eligible: [WindowCandidate]
    ) -> WindowCandidate? {
        if let titled = uniqueTitleMatch(title: title, among: appWindows) {
            return titled
        }
        // An application that keeps several windows usually shows one of them and hides the
        // others, for example a background tab window. The visible one is the window of the app.
        let visible = eligible.filter(\.isOnScreen)
        if visible.count == 1 { return visible[0] }
        // A single real window of the application is unambiguous, also when it is on another Space.
        if eligible.count == 1 { return eligible[0] }
        return nil
    }

    /// The one window that carries the given title.
    ///
    /// A title that several windows carry is ambiguous, so no window is reported. A title that
    /// changed a little is accepted when only one window contains it or is contained by it.
    static func uniqueTitleMatch(title: String?, among candidates: [WindowCandidate]) -> WindowCandidate? {
        guard let title, !title.isEmpty else { return nil }
        let exact = candidates.filter { $0.title == title }
        if exact.count == 1 { return exact[0] }
        if exact.count > 1 { return nil }
        let containing = candidates.filter { candidate in
            guard let candidateTitle = candidate.title, !candidateTitle.isEmpty else { return false }
            return title.contains(candidateTitle) || candidateTitle.contains(title)
        }
        return containing.count == 1 ? containing[0] : nil
    }
}
