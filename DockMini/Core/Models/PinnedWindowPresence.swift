import Foundation

/// Decides whether a pinned item should be removed after a periodic presence check.
enum PinnedWindowPresence {
    /// A window must be missing this many consecutive checks before its item is removed, so a brief disappearance
    /// during a window transition does not remove the item.
    static let requiredConsecutiveMisses = 2

    enum Decision: Equatable {
        case keep(consecutiveMisses: Int)
        case remove
    }

    static func decision(processRunning: Bool, windowPresent: Bool, consecutiveMisses: Int) -> Decision {
        guard processRunning else { return .remove }
        guard !windowPresent else { return .keep(consecutiveMisses: 0) }
        let misses = consecutiveMisses + 1
        return misses >= requiredConsecutiveMisses ? .remove : .keep(consecutiveMisses: misses)
    }
}
