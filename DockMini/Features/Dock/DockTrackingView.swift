import AppKit
import SwiftUI

struct DockTrackingView: NSViewRepresentable {
    let onPointerEntered: () -> Void
    let onPointerExited: () -> Void

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.onPointerEntered = onPointerEntered
        view.onPointerExited = onPointerExited
        return view
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.onPointerEntered = onPointerEntered
        view.onPointerExited = onPointerExited
    }

    final class TrackingView: NSView {
        var onPointerEntered: (() -> Void)?
        var onPointerExited: (() -> Void)?
        private var trackingArea: NSTrackingArea?

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let trackingArea {
                removeTrackingArea(trackingArea)
            }
            let trackingArea = NSTrackingArea(
                rect: bounds,
                options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self
            )
            addTrackingArea(trackingArea)
            self.trackingArea = trackingArea
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func mouseEntered(with event: NSEvent) {
            onPointerEntered?()
        }

        override func mouseExited(with event: NSEvent) {
            onPointerExited?()
        }
    }
}
