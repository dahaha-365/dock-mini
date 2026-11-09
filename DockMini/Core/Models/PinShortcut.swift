import Foundation

enum PinShortcut: String, CaseIterable, Identifiable, Codable, Sendable {
    case commandOptionP
    case commandShiftP
    case controlOptionP
    case disabled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .commandOptionP: "⌘⌥P"
        case .commandShiftP: "⌘⇧P"
        case .controlOptionP: "⌃⌥P"
        case .disabled: ""
        }
    }

}
