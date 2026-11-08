import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    private let environment: AppEnvironment

    init(environment: AppEnvironment) {
        self.environment = environment
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 680),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = DockStrings.text(.settingsTitle, language: environment.configuration.language)
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: SettingsView().environmentObject(environment)
        )
        super.init(window: window)
        window.delegate = self
        window.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    func showSettings() {
        window?.title = DockStrings.text(.settingsTitle, language: environment.configuration.language)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refreshLocalizedTitle() {
        window?.title = DockStrings.text(.settingsTitle, language: environment.configuration.language)
    }

    override func close() {
        super.close()
    }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowDidBecomeKey(_ notification: Notification) {
        environment.refreshPermissionStatuses()
        environment.refreshWindowPinningPermission()
    }

    func windowDidBecomeMain(_ notification: Notification) {
        environment.refreshPermissionStatuses()
        environment.refreshWindowPinningPermission()
    }
}
