import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    private let environment: AppEnvironment
    private var externalApplicationRestoreTask: Task<Void, Never>?
    private var shouldRestoreAfterExternalApplication = false
    private var didObserveSystemSettings = false
    private var didObserveSystemSettingsWindow = false
    private var systemSettingsProcessIdentifier: pid_t?

    init(environment: AppEnvironment) {
        self.environment = environment
        let screen = NSScreen.main ?? NSScreen.screens.first
        let screenHeight = screen?.frame.height ?? 900
        let maximumContentHeight = screen.map {
            $0.visibleFrame.height - SettingsWindowSizing.visibleFrameAllowance
        }
        let windowMinimumContentHeight = SettingsWindowSizing.minimumWindowContentHeight(
            maximumContentHeight: maximumContentHeight
        )
        let window = NSWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: 560,
                height: SettingsWindowSizing.defaultContentHeight(
                    forScreenHeight: screenHeight,
                    maximumContentHeight: maximumContentHeight
                )
            ),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: 500, height: windowMinimumContentHeight)
        window.title = DockStrings.text(.settingsTitle, language: environment.configuration.language)
        window.isReleasedWhenClosed = false
        let hostingController = NSHostingController(
            rootView: SettingsView(minimumContentHeight: windowMinimumContentHeight)
                .environmentObject(environment)
        )
        // Keep SwiftUI's content-fitting behavior from resizing the NSWindow back to its intrinsic form height.
        hostingController.sizingOptions = []
        window.contentViewController = hostingController
        super.init(window: window)
        window.delegate = self
        window.center()
        if let screen, window.frame.height > screen.visibleFrame.height {
            // Keep the title bar reachable when the requested 1.6x height exceeds the visible screen.
            var frame = window.frame
            frame.origin.x = screen.visibleFrame.midX - frame.width / 2
            frame.origin.y = screen.visibleFrame.maxY - frame.height
            window.setFrameOrigin(frame.origin)
        }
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

    func prepareForExternalApplication() {
        shouldRestoreAfterExternalApplication = true
        didObserveSystemSettings = false
        didObserveSystemSettingsWindow = false
        systemSettingsProcessIdentifier = nil
        externalApplicationRestoreTask?.cancel()
        externalApplicationRestoreTask = Task { @MainActor [weak self] in
            // Bound the polling: if the user never returns to Dock Mini (for example they quit System
            // Settings from the menu bar), the window-list checks must not run for the window's life.
            let maxIterations = 150 // 150 × 400 ms = 60 s, well beyond a normal settings round trip.
            var iterations = 0
            while !Task.isCancelled, iterations < maxIterations {
                iterations += 1
                do {
                    try await Task.sleep(for: .milliseconds(400))
                } catch {
                    return
                }
                guard let self,
                      self.shouldRestoreAfterExternalApplication,
                      let window = self.window,
                      window.isVisible
                else { return }

                let frontmostApplication = NSWorkspace.shared.frontmostApplication
                if let systemSettings = frontmostApplication,
                   systemSettings.bundleIdentifier == "com.apple.systempreferences" {
                    self.didObserveSystemSettings = true
                    self.systemSettingsProcessIdentifier = systemSettings.processIdentifier
                    if self.hasWindow(for: systemSettings.processIdentifier) {
                        self.didObserveSystemSettingsWindow = true
                    }
                    continue
                }
                guard self.didObserveSystemSettings else { continue }
                if self.didObserveSystemSettingsWindow,
                   let systemSettingsProcessIdentifier = self.systemSettingsProcessIdentifier,
                   !self.hasWindow(for: systemSettingsProcessIdentifier) {
                    self.restoreSettingsWindow(window)
                    if window.isKeyWindow {
                        self.finishExternalApplicationRestoration()
                        return
                    }
                    continue
                }
                guard frontmostApplication?.processIdentifier == ProcessInfo.processInfo.processIdentifier else { continue }
                self.restoreSettingsWindow(window)
                guard window.isKeyWindow else { continue }
                self.finishExternalApplicationRestoration()
                return
            }
        }
    }

    func restoreAfterExternalApplication() {
        guard shouldRestoreAfterExternalApplication,
              didObserveSystemSettings,
              let window,
              window.isVisible,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == ProcessInfo.processInfo.processIdentifier,
              didObserveSystemSettingsWindow
        else { return }
        restoreSettingsWindow(window)
        if window.isKeyWindow {
            finishExternalApplicationRestoration()
        }
    }

    private func restoreSettingsWindow(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }

    private func hasWindow(for processIdentifier: pid_t) -> Bool {
        guard let windowList = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return true
        }
        return windowList.contains { window in
            guard let ownerPID = window[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == processIdentifier,
                  let layer = window[kCGWindowLayer as String] as? Int
            else { return false }
            return layer == 0
        }
    }

    private func finishExternalApplicationRestoration() {
        shouldRestoreAfterExternalApplication = false
        didObserveSystemSettings = false
        didObserveSystemSettingsWindow = false
        systemSettingsProcessIdentifier = nil
        externalApplicationRestoreTask?.cancel()
        externalApplicationRestoreTask = nil
    }

    func refreshLocalizedTitle() {
        window?.title = DockStrings.text(.settingsTitle, language: environment.configuration.language)
    }

    override func close() {
        externalApplicationRestoreTask?.cancel()
        externalApplicationRestoreTask = nil
        super.close()
    }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowDidBecomeMain(_ notification: Notification) {
        environment.refreshPermissionStatusAndRetry()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        environment.refreshPermissionStatusAndRetry()
        restoreAfterExternalApplication()
    }
}
