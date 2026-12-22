import AppKit
import SwiftUI

/// Owns authorization state and the polling that follows a permission request or a trip to
/// System Settings.
///
/// Pulling this out of the app environment keeps the three permission flags, the prompt hint and
/// their refresh tasks in one place. The flags are `@Published` so the settings pane observes them
/// directly; the environment keeps thin forwarding members so the SwiftUI bindings do not change.
@MainActor
final class PermissionCoordinator: ObservableObject {
    @Published private(set) var isInputMonitoringAuthorized = false
    @Published private(set) var isAccessibilityAuthorized = false
    @Published private(set) var isScreenRecordingAuthorized = false
    @Published private(set) var promptHint: PrivacySettingsPane?

    /// Called after a status refresh when the Input Monitoring/Accessibility grants changed, so the
    /// owner can start or stop pin monitoring.
    var onPinningPermissionChanged: (() -> Void)?
    /// Called immediately before opening System Settings, so the owner can park the settings window.
    var onWillOpenExternalSettings: (() -> Void)?
    /// Called when a System Settings URL cannot be opened, to present the failure alert.
    var onSettingsOpenFailed: ((PrivacySettingsPane) -> Void)?

    private var permissionManager: PermissionManaging
    private var statusRefreshTask: Task<Void, Never>?
    private var promptHintTask: Task<Void, Never>?

    init(permissionManager: PermissionManaging) {
        self.permissionManager = permissionManager
        self.permissionManager.onSettingsOpenFailed = { [weak self] pane in
            self?.onSettingsOpenFailed?(pane)
        }
    }

    // MARK: Status

    func refreshStatuses() {
        let wasInputMonitoringAuthorized = isInputMonitoringAuthorized
        let wasAccessibilityAuthorized = isAccessibilityAuthorized
        isInputMonitoringAuthorized = permissionManager.inputMonitoringAuthorized()
        isAccessibilityAuthorized = permissionManager.accessibilityAuthorized()
        isScreenRecordingAuthorized = permissionManager.screenRecordingAuthorized()
        if wasInputMonitoringAuthorized != isInputMonitoringAuthorized ||
            wasAccessibilityAuthorized != isAccessibilityAuthorized {
            onPinningPermissionChanged?()
        }
        if let promptHint, isAuthorized(promptHint) {
            self.promptHint = nil
        }
    }

    func isAuthorized(_ pane: PrivacySettingsPane) -> Bool {
        switch pane {
        case .accessibility: permissionManager.accessibilityAuthorized()
        case .inputMonitoring: permissionManager.inputMonitoringAuthorized()
        case .screenRecording: permissionManager.screenRecordingAuthorized()
        }
    }

    var allAuthorized: Bool {
        isInputMonitoringAuthorized && isAccessibilityAuthorized && isScreenRecordingAuthorized
    }

    // MARK: Requests

    func requestInputMonitoring() {
        _ = permissionManager.requestInputMonitoringAccess()
        schedulePromptHint(for: .inputMonitoring)
        refreshStatuses()
        onPinningPermissionChanged?()
        startStatusRefresh()
    }

    func requestAccessibility() {
        _ = permissionManager.requestAccessibilityAccess()
        schedulePromptHint(for: .accessibility)
        refreshStatuses()
        onPinningPermissionChanged?()
        startStatusRefresh()
    }

    func requestScreenRecording() {
        _ = permissionManager.requestScreenRecordingAccess()
        schedulePromptHint(for: .screenRecording)
        refreshStatuses()
        startStatusRefresh()
    }

    // MARK: Opening System Settings

    func openInputMonitoringSettings() {
        onWillOpenExternalSettings?()
        permissionManager.openInputMonitoringSettings()
        startStatusRefresh()
    }

    func openAccessibilitySettings() {
        onWillOpenExternalSettings?()
        permissionManager.openAccessibilitySettings()
        startStatusRefresh()
    }

    func openScreenRecordingSettings() {
        onWillOpenExternalSettings?()
        permissionManager.openScreenRecordingSettings()
        startStatusRefresh()
    }

    // MARK: Tasks

    /// Re-checks the non-prompting preflight statuses for up to a minute after a request or settings
    /// visit, stopping early once every grant is present.
    func startStatusRefresh() {
        statusRefreshTask?.cancel()
        statusRefreshTask = Task { @MainActor [weak self] in
            for _ in 0..<240 {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                } catch {
                    return
                }
                guard let self else { return }
                self.refreshStatuses()
                if self.allAuthorized {
                    return
                }
            }
        }
    }

    /// A system prompt normally takes focus from Dock Mini, so an active app with no grant after a
    /// short delay suggests no prompt appeared; surface a hint pointing at the right settings pane.
    private func schedulePromptHint(for pane: PrivacySettingsPane) {
        promptHint = nil
        promptHintTask?.cancel()
        promptHintTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(2))
            } catch {
                return
            }
            guard let self, !self.isAuthorized(pane), NSApp.isActive else { return }
            self.promptHint = pane
        }
    }

    func shutdown() {
        statusRefreshTask?.cancel()
        statusRefreshTask = nil
        promptHintTask?.cancel()
        promptHintTask = nil
    }

    deinit {
        // An explicit shutdown() is still the owner's contract; this is a backstop for both tasks.
        statusRefreshTask?.cancel()
        promptHintTask?.cancel()
    }
}
