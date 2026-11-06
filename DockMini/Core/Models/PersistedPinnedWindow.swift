import Foundation

struct PersistedPinnedWindow: Codable, Equatable, Identifiable, Sendable {
    static let currentSchemaVersion = 1

    let id: UUID
    let bundleIdentifier: String
    let displayLabel: String
    let createdAt: Date

    init(id: UUID, bundleIdentifier: String, displayLabel: String, createdAt: Date) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayLabel = displayLabel
        self.createdAt = createdAt
    }

    init(window: PinnedWindow) {
        id = window.id
        bundleIdentifier = window.bundleIdentifier
        displayLabel = window.displayLabel
        createdAt = window.addedAt
    }
}

struct PersistedDockState: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let items: [PersistedPinnedWindow]

    init(items: [PersistedPinnedWindow], schemaVersion: Int = PersistedPinnedWindow.currentSchemaVersion) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}
