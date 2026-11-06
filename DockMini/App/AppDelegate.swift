import AppKit
import os

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "lifecycle")
    private let singleInstanceLock = SingleInstanceLock()
    private var isPrimaryInstance = false
    var appEnvironment: AppEnvironment?

    func applicationWillFinishLaunching(_ notification: Notification) {
        switch singleInstanceLock.acquire() {
        case .acquired:
            isPrimaryInstance = true
        case .alreadyRunning:
            logger.info("Another Dock Mini instance is already running; exiting this instance")
            NSApp.terminate(nil)
        case let .failed(errorCode):
            logger.error("Unable to acquire the single-instance lock: \(errorCode, privacy: .public)")
            NSApp.terminate(nil)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard isPrimaryInstance else { return }
        // The app is menu-bar-first. The edge panel is owned by AppEnvironment.
        NSApp.setActivationPolicy(.accessory)
        logger.info("Dock Mini launched")
    }

    @MainActor
    func startDockMini(using environment: AppEnvironment) {
        guard isPrimaryInstance else { return }
        appEnvironment = environment
        environment.startDockPanel()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        appEnvironment?.applicationDidBecomeActive()
    }

    func applicationWillTerminate(_ notification: Notification) {
        appEnvironment?.shutdown()
        singleInstanceLock.release()
        logger.info("Dock Mini terminating")
    }
}
