import Combine
import Foundation

@MainActor
final class DockStore: ObservableObject {
    @Published private(set) var items: [PersistedPinnedWindow] = []
    @Published private(set) var isPersistenceEnabled: Bool

    private let defaults: UserDefaults
    private let stateKey = "dockMini.pinnedDockState.v1"
    private let enabledKey = "dockMini.pinnedPersistenceEnabled"
    private let legacyKey = "dockMini.pinnedWindows"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isPersistenceEnabled = defaults.bool(forKey: enabledKey)
        if isPersistenceEnabled {
            load()
        }
    }

    func enable(with windows: [PinnedWindow]) {
        guard !isPersistenceEnabled else { return }
        isPersistenceEnabled = true
        defaults.set(true, forKey: enabledKey)
        if !windows.isEmpty {
            items = windows.map(PersistedPinnedWindow.init(window:))
        } else {
            items = migrateLegacyItems() ?? []
        }
        defaults.removeObject(forKey: legacyKey)
        save()
    }

    func disableAndClear() {
        isPersistenceEnabled = false
        items = []
        defaults.set(false, forKey: enabledKey)
        defaults.removeObject(forKey: stateKey)
        defaults.removeObject(forKey: legacyKey)
    }

    func replaceAll(with windows: [PinnedWindow]) {
        guard isPersistenceEnabled else { return }
        items = windows.map(PersistedPinnedWindow.init(window:))
        save()
    }

    func remove(id: UUID) {
        guard isPersistenceEnabled else { return }
        items.removeAll { $0.id == id }
        save()
    }

    func clearAll() {
        items = []
        defaults.removeObject(forKey: stateKey)
        defaults.removeObject(forKey: legacyKey)
    }

    private func load() {
        guard let data = defaults.data(forKey: stateKey),
              let state = try? JSONDecoder().decode(PersistedDockState.self, from: data),
              state.schemaVersion == PersistedPinnedWindow.currentSchemaVersion
        else {
            items = []
            return
        }
        items = state.items
    }

    private func migrateLegacyItems() -> [PersistedPinnedWindow]? {
        guard let data = defaults.data(forKey: legacyKey),
              let legacyItems = try? JSONDecoder().decode([LegacyPinnedWindow].self, from: data)
        else { return nil }
        return legacyItems.map { item in
            PersistedPinnedWindow(
                id: item.id,
                bundleIdentifier: item.bundleIdentifier,
                displayLabel: Self.safeLabel(for: item.bundleIdentifier),
                createdAt: item.addedAt
            )
        }
    }

    private func save() {
        guard isPersistenceEnabled,
              let data = try? JSONEncoder().encode(PersistedDockState(items: items))
        else { return }
        defaults.set(data, forKey: stateKey)
    }

    private static func safeLabel(for bundleIdentifier: String) -> String {
        bundleIdentifier.split(separator: ".").last.map(String.init) ?? bundleIdentifier
    }
}

private struct LegacyPinnedWindow: Decodable {
    let id: UUID
    let bundleIdentifier: String
    let addedAt: Date
}
