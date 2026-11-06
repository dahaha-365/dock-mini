import Foundation

struct DockRevealStateMachine: Sendable {
    enum Event: Sendable {
        case start(autoHide: Bool)
        case revealRequested
        case pointerEntered
        case pointerExited(autoHide: Bool, delay: Double)
        case previewEntered
        case previewExited(autoHide: Bool, delay: Double)
        case hideDelayElapsed
        case autoHideChanged(enabled: Bool, delay: Double)
        case stop
    }

    enum Effect: Equatable, Sendable {
        case reveal
        case hide
        case scheduleHide(after: Double)
        case cancelHide
    }

    private(set) var isRevealed = false
    private var isPointerInside = false
    private var isPreviewInside = false
    private var hidePending = false

    mutating func handle(_ event: Event) -> [Effect] {
        switch event {
        case let .start(autoHide):
            isRevealed = !autoHide
            isPointerInside = false
            isPreviewInside = false
            hidePending = false
            return [autoHide ? .hide : .reveal]
        case .revealRequested:
            let wasRevealed = isRevealed
            isRevealed = true
            return wasRevealed ? [] : [.reveal]
        case .pointerEntered:
            isPointerInside = true
            let hadPendingHide = hidePending
            hidePending = false
            let wasRevealed = isRevealed
            isRevealed = true
            return (hadPendingHide ? [.cancelHide] : []) + (wasRevealed ? [] : [.reveal])
        case let .pointerExited(autoHide, delay):
            isPointerInside = false
            guard !isPreviewInside else { return [] }
            guard autoHide, isRevealed, !hidePending else { return [] }
            hidePending = true
            return [.scheduleHide(after: max(0, delay))]
        case .previewEntered:
            isPreviewInside = true
            let hadPendingHide = hidePending
            hidePending = false
            let wasRevealed = isRevealed
            isRevealed = true
            return (hadPendingHide ? [.cancelHide] : []) + (wasRevealed ? [] : [.reveal])
        case let .previewExited(autoHide, delay):
            isPreviewInside = false
            guard !isPointerInside, autoHide, isRevealed, !hidePending else { return [] }
            hidePending = true
            return [.scheduleHide(after: max(0, delay))]
        case .hideDelayElapsed:
            guard hidePending else { return [] }
            hidePending = false
            isRevealed = false
            return [.hide]
        case let .autoHideChanged(enabled, delay):
            guard enabled else {
                let hadPendingHide = hidePending
                hidePending = false
                let wasRevealed = isRevealed
                isRevealed = true
                return (hadPendingHide ? [.cancelHide] : []) + (wasRevealed ? [] : [.reveal])
            }
            guard isRevealed else { return [] }
            hidePending = true
            if isPointerInside || isPreviewInside {
                hidePending = false
                return []
            }
            return [.scheduleHide(after: max(0, delay))]
        case .stop:
            let hadPendingHide = hidePending
            hidePending = false
            isRevealed = false
            isPointerInside = false
            isPreviewInside = false
            return (hadPendingHide ? [.cancelHide] : []) + [.hide]
        }
    }
}
