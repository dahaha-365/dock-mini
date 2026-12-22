import Foundation

struct WindowDragSession: Sendable {
    enum FinishResult: Equatable, Sendable {
        case accepted(WindowCandidate)
        case noEligibleOrigin
        case outsideDropTarget
        case dragTooShort
    }

    private(set) var origin: WindowCandidate?
    private var startPoint: CGPoint?
    private var crossedThreshold = false
    private var moved = false
    private var originRequested = false
    private let threshold: CGFloat
    var hasCrossedThreshold: Bool { crossedThreshold }
    /// Whether the drag crossed the threshold and the window it started on still has to be resolved.
    ///
    /// The window is resolved only once a press really became a drag, so a click never walks the window
    /// list and never messages the application under the pointer.
    var needsOriginResolution: Bool { crossedThreshold && !originRequested }

    init(threshold: CGFloat = 8) {
        self.threshold = threshold
    }

    mutating func begin(at point: CGPoint, candidate: WindowCandidate? = nil) {
        startPoint = point
        origin = candidate
        crossedThreshold = false
        moved = false
        originRequested = false
    }

    mutating func move(to point: CGPoint) {
        guard let startPoint else { return }
        let distance = hypot(point.x - startPoint.x, point.y - startPoint.y)
        moved = moved || distance > 0
        crossedThreshold = crossedThreshold || distance >= threshold
    }

    mutating func markOriginRequested() {
        originRequested = true
    }

    /// Binds the window the gesture started on, once it has been resolved. A gesture that already ended ignores it.
    mutating func setOrigin(_ candidate: WindowCandidate?) {
        guard startPoint != nil else { return }
        origin = candidate
    }

    mutating func finish(isDropTarget: Bool) -> FinishResult? {
        guard startPoint != nil else {
            reset()
            return nil
        }
        defer { reset() }
        guard moved else { return nil }
        guard crossedThreshold else { return .dragTooShort }
        guard let origin else { return isDropTarget ? .noEligibleOrigin : nil }
        guard isDropTarget else { return .outsideDropTarget }
        return .accepted(origin)
    }

    mutating func reset() {
        origin = nil
        startPoint = nil
        crossedThreshold = false
        moved = false
        originRequested = false
    }
}
