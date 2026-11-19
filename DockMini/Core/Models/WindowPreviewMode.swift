import Foundation

enum WindowPreviewMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case live
    case pinnedSnapshot
    case disabled

    var id: String { rawValue }

    /// Whether hovering a pinned item opens the preview panel.
    var showsPreview: Bool { self != .disabled }
}
