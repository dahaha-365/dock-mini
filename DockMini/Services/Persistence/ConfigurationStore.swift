import Foundation
import os

/// Owns persistence of the dock configuration.
///
/// Centralizing the `UserDefaults` key, coding and validation in one place keeps the read and write
/// contracts in sync: previously the same encode/decode logic was duplicated across the app
/// environment's initializer and two write paths, with the key string hard-coded in each.
@MainActor
final class ConfigurationStore {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "configuration")
    private let defaults: UserDefaults
    private let key = "dockMini.configuration"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The persisted configuration, or nil when nothing valid is stored. A corrupt value is ignored
    /// rather than crashing launch, and leaves a trace through the unified logging system.
    func load() -> DockConfiguration? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(DockConfiguration.self, from: data).validated()
        } catch {
            logger.error("Failed to decode dock configuration: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Encodes and stores the configuration. A validation pass keeps persisted values in range.
    func save(_ configuration: DockConfiguration) {
        do {
            let data = try JSONEncoder().encode(configuration.validated())
            defaults.set(data, forKey: key)
        } catch {
            logger.error("Failed to encode dock configuration: \(error.localizedDescription, privacy: .public)")
        }
    }
}
