import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class PermissionManager: PermissionManaging {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "permissions")
    var onSettingsOpenFailed: ((PrivacySettingsPane) -> Void)?

    func accessibilityAuthorized() -> Bool {
        AXIsProcessTrusted()
    }

    func requestAccessibilityAccess() -> Bool {
        guard !accessibilityAuthorized() else { return true }
        activateForSystemPrompt()
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        return accessibilityAuthorized()
    }

    func openAccessibilitySettings() {
        openPrivacySettings(pane: .accessibility)
    }

    func inputMonitoringAuthorized() -> Bool {
        CGPreflightListenEventAccess()
    }

    func requestInputMonitoringAccess() -> Bool {
        guard !inputMonitoringAuthorized() else { return true }
        activateForSystemPrompt()
        _ = CGRequestListenEventAccess()
        return inputMonitoringAuthorized()
    }

    func openInputMonitoringSettings() {
        openPrivacySettings(pane: .inputMonitoring)
    }

    func screenRecordingAuthorized() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    func requestScreenRecordingAccess() -> Bool {
        guard !screenRecordingAuthorized() else { return true }
        activateForSystemPrompt()
        _ = CGRequestScreenCaptureAccess()
        return screenRecordingAuthorized()
    }

    func openScreenRecordingSettings() {
        openPrivacySettings(pane: .screenRecording)
    }

    /// macOS presents permission prompts behind a background app's windows, so bring Dock Mini forward first.
    private func activateForSystemPrompt() {
        NSApp.activate(ignoringOtherApps: true)
    }

    private func openPrivacySettings(pane: PrivacySettingsPane) {
        let urls = PrivacySettingsURLBuilder.urls(
            for: pane,
            macOSMajorVersion: ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        )
        guard !urls.isEmpty else {
            logger.error("Unable to construct System Settings URLs")
            onSettingsOpenFailed?(pane)
            return
        }
        openSettingsURL(urls, at: 0, pane: pane)
    }

    private func openSettingsURL(_ urls: [URL], at index: Int, pane: PrivacySettingsPane) {
        guard urls.indices.contains(index) else {
            logger.error("Unable to open System Settings or its privacy pane")
            onSettingsOpenFailed?(pane)
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open(urls[index], configuration: configuration) { [weak self] _, error in
            guard let error else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.logger.error("System Settings URL failed: \(error.localizedDescription, privacy: .public)")
                self.openSettingsURL(urls, at: index + 1, pane: pane)
            }
        }
    }
}
