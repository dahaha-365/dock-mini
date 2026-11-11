import AppKit
import os

@MainActor
enum AppRelauncher {
    private static let logger = Logger(subsystem: "com.dockmini.app", category: "lifecycle")

    /// Launches a helper that waits for this process to exit before reopening the bundle.
    /// The single-instance lock would otherwise make a new process exit immediately.
    static func relaunch() {
        let script = "while kill -0 \"$1\" 2>/dev/null; do sleep 0.1; done; /usr/bin/open \"$2\""
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        do {
            try process.run()
        } catch {
            logger.error("Unable to start relaunch helper: \(error.localizedDescription, privacy: .public)")
            return
        }
        NSApp.terminate(nil)
    }
}
