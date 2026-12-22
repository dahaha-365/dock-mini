import Combine
import Foundation

/// Applies a dock item's hover state only after the pointer has settled on it.
///
/// Sweeping across the panel must not rebuild the item list for every item the pointer passes, so
/// entering an item starts a short settle delay. Leaving an item cancels a pending settle and clears
/// an applied hover state right away.
@MainActor
final class DockHoverSettle: ObservableObject {
    /// Short enough to stay below the threshold of perception, long enough that a sweep across the
    /// panel applies no hover state at all.
    nonisolated static let settleDelay: Duration = .milliseconds(50)

    @Published private(set) var hoveredWindowID: UUID?
    private var settleTask: Task<Void, Never>?
    private let delay: Duration

    init(delay: Duration = DockHoverSettle.settleDelay) {
        self.delay = delay
    }

    func pointerEntered(_ id: UUID) {
        settleTask?.cancel()
        let delay = self.delay
        settleTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            self.hoveredWindowID = id
            self.settleTask = nil
        }
    }

    func pointerExited(_ id: UUID) {
        settleTask?.cancel()
        settleTask = nil
        if hoveredWindowID == id {
            hoveredWindowID = nil
        }
    }
}
