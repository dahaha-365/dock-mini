import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class PermissionManager: PermissionManaging {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "permissions")
    private var inputMonitoringFallbackTask: Task<Void, Never>?

    func accessibilityTrusted(prompt: Bool) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        openPrivacySettings(pane: "Privacy_Accessibility")
    }

    func inputMonitoringAuthorized() -> Bool {
        CGPreflightListenEventAccess()
    }

    func requestInputMonitoringAccess() -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let isAuthorized = CGRequestListenEventAccess()
        inputMonitoringFallbackTask?.cancel()
        guard !isAuthorized else { return inputMonitoringAuthorized() }

        inputMonitoringFallbackTask = Task { @MainActor [weak self] in
            for _ in 0..<10 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard !Task.isCancelled, let self else { return }
                if self.inputMonitoringAuthorized() { return }
            }
            guard let self else { return }
            self.openInputMonitoringSettings()
        }
        return inputMonitoringAuthorized()
    }

    func openInputMonitoringSettings() {
        openPrivacySettings(pane: "Privacy_ListenEvent")
    }

    func screenRecordingAuthorized() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    func requestScreenRecordingAccess() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    func openScreenRecordingSettings() {
        openPrivacySettings(pane: "Privacy_ScreenCapture")
    }

    private func openPrivacySettings(pane: String) {
        guard let settingsURL = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(pane)") else {
            logger.error("Unable to construct System Settings privacy URL")
            return
        }
        guard NSWorkspace.shared.open(settingsURL) else {
            logger.error("Unable to open the requested System Settings privacy pane")
            return
        }
    }

}
