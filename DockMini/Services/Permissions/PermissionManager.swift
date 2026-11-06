import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class PermissionManager: PermissionManaging {
    private var inputMonitoringFallbackTask: Task<Void, Never>?

    func accessibilityTrusted(prompt: Bool) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func inputMonitoringAuthorized() -> Bool {
        CGPreflightListenEventAccess()
    }

    func requestInputMonitoringAccess() -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let isAuthorized = CGRequestListenEventAccess()
        inputMonitoringFallbackTask?.cancel()
        guard !isAuthorized else { return true }

        inputMonitoringFallbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled,
                  let self,
                  !self.inputMonitoringAuthorized()
            else { return }
            self.openInputMonitoringSettings()
        }
        return false
    }

    func openInputMonitoringSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func screenRecordingAuthorized() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    func requestScreenRecordingAccess() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    func openScreenRecordingSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

}
