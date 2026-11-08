import Foundation

enum DockItemDragResolver {
    static func shouldRemove(at point: CGPoint, panelFrame: CGRect) -> Bool {
        !panelFrame.contains(point)
    }
}
