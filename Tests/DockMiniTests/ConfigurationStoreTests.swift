import XCTest
@testable import DockMini

@MainActor
final class ConfigurationStoreTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suiteName = "ConfigurationStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        return defaults
    }

    func testSaveThenLoadRoundTripsValidatedConfiguration() {
        let defaults = makeDefaults()
        let store = ConfigurationStore(defaults: defaults)
        var configuration = DockConfiguration()
        configuration.dockLength = 420
        configuration.thickness = 72

        store.save(configuration)
        let loaded = store.load()

        XCTAssertEqual(loaded?.dockLength, 420)
        XCTAssertEqual(loaded?.thickness, 72)
    }

    func testLoadReturnsNilWhenNothingIsStored() {
        let store = ConfigurationStore(defaults: makeDefaults())
        XCTAssertNil(store.load())
    }

    func testLoadIgnoresCorruptDataInsteadOfCrashing() {
        let defaults = makeDefaults()
        defaults.set(Data("not-json".utf8), forKey: "dockMini.configuration")
        let store = ConfigurationStore(defaults: defaults)
        XCTAssertNil(store.load())
    }
}
