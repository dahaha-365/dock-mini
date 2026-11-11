import Foundation
import os
import ServiceManagement

@MainActor
protocol LaunchAtLoginManaging {
    var state: LaunchAtLoginState { get }
    func setEnabled(_ enabled: Bool) throws
    func openLoginItemsSettings()
}

@MainActor
final class LaunchAtLoginService: LaunchAtLoginManaging {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "launch-at-login")

    var state: LaunchAtLoginState {
        switch SMAppService.mainApp.status {
        case .notRegistered: .disabled
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notFound: .notFound
        @unknown default: .notFound
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            logger.error("Launch-at-login change failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
