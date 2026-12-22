import CoreGraphics

/// The title and real frame of an Accessibility window of an application.
struct AccessibilityWindowFrame: Equatable, Sendable {
    let title: String?
    let frame: CGRect
}

/// Recognises a window that Stage Manager presents as a strip thumbnail.
///
/// Under Stage Manager the window server keeps the window's own identity but reports the thumbnail's
/// smaller frame, and ScreenCaptureKit hands out that skewed thumbnail as the window's capture.
/// Accessibility keeps reporting the window at its real frame, so comparing the two tells the
/// presentation apart: a thumbnail is the whole window scaled down on both sides.
enum StageManagerPresentationResolver {
    /// Both sides of a thumbnail shrink to at most this share of the real window. A real resize
    /// keeps the window's own frame, and a transient disagreement on one side only is not a thumbnail.
    static let maximumScale: CGFloat = 0.75

    static func isThumbnail(
        windowFrame: CGRect,
        windowTitle: String?,
        accessibilityWindows: [AccessibilityWindowFrame]
    ) -> Bool {
        guard let title = windowTitle, !title.isEmpty else { return false }
        let matched = accessibilityWindows.filter { candidate in
            guard let candidateTitle = candidate.title, !candidateTitle.isEmpty else { return false }
            return candidateTitle == title
                || candidateTitle.contains(title)
                || title.contains(candidateTitle)
        }
        guard !matched.isEmpty else { return false }
        // One Accessibility window that already sits at the reported frame means the window server
        // reports a real window, so the frame is not a thumbnail.
        return matched.allSatisfy { isScaledDown(windowFrame, comparedTo: $0.frame) }
    }

    /// The CoreGraphics window that presents an Accessibility window under Stage Manager.
    ///
    /// The presentation is the process window scaled down on both sides. When both sides report a
    /// title, the titles have to agree. When a title is missing, only a sole scaled-down window is
    /// accepted; a title that disagrees is never matched.
    static func match(
        for window: AccessibilityWindowFrame,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        let scaled = candidates.filter {
            $0.isOnScreen && isScaledDown($0.bounds, comparedTo: window.frame)
        }
        guard !scaled.isEmpty else { return nil }
        guard let title = window.title, !title.isEmpty else {
            return scaled.count == 1 ? scaled[0] : nil
        }
        let exact = scaled.filter { $0.title == title }
        if exact.count == 1 { return exact[0] }
        if exact.count > 1 { return nil }
        let titled = scaled.filter { $0.title?.isEmpty == false }
        let containing = titled.filter { candidate in
            guard let candidateTitle = candidate.title else { return false }
            return title.contains(candidateTitle) || candidateTitle.contains(title)
        }
        if containing.count == 1 { return containing[0] }
        if containing.count > 1 { return nil }
        // CoreGraphics may hide the window title; a sole untitled scaled-down window is still the
        // presentation. A titled window with another title is a different window.
        guard scaled.count == 1, scaled[0].title?.isEmpty ?? true else { return nil }
        return scaled[0]
    }

    /// Both sides of a presentation are at most this share of the real window. A single side that
    /// shrinks is a resize or a reporting disagreement, not a thumbnail.
    static func isScaledDown(_ frame: CGRect, comparedTo realFrame: CGRect) -> Bool {
        guard realFrame.width > 0, realFrame.height > 0, frame.width > 0, frame.height > 0 else { return false }
        return frame.width / realFrame.width <= maximumScale
            && frame.height / realFrame.height <= maximumScale
    }
}
