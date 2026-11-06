import Foundation

struct WindowDragSession: Sendable {
    enum FinishResult: Equatable, Sendable {
        case accepted(WindowCandidate)
        case noEligibleOrigin
        case outsideDropTarget
        case staleOrigin
        case dragTooShort
    }

    private(set) var origin: WindowCandidate?
    private var startPoint: CGPoint?
    private var crossedThreshold = false
    private var moved = false
    private let threshold: CGFloat
    var hasCrossedThreshold: Bool { crossedThreshold }

    init(threshold: CGFloat = 8) {
        self.threshold = threshold
    }

    mutating func begin(at point: CGPoint, candidate: WindowCandidate?) {
        startPoint = point
        origin = candidate
        crossedThreshold = false
        moved = false
    }

    mutating func move(to point: CGPoint) {
        guard let startPoint else { return }
        let distance = hypot(point.x - startPoint.x, point.y - startPoint.y)
        moved = moved || distance > 0
        crossedThreshold = crossedThreshold || distance >= threshold
    }

    mutating func finish(isDropTarget: Bool, originIsCurrent: Bool) -> FinishResult? {
        guard startPoint != nil else {
            reset()
            return nil
        }
        defer { reset() }
        guard moved else { return nil }
        guard crossedThreshold else { return .dragTooShort }
        guard let origin else { return isDropTarget ? .noEligibleOrigin : nil }
        guard isDropTarget else { return .outsideDropTarget }
        guard originIsCurrent else { return .staleOrigin }
        return .accepted(origin)
    }

    mutating func reset() {
        origin = nil
        startPoint = nil
        crossedThreshold = false
        moved = false
    }
}
