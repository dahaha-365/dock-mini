import Foundation

enum WindowPreviewMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case live
    case pinnedSnapshot

    var id: String { rawValue }
}
