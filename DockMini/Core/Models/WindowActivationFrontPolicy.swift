import Foundation

/// What a request to bring an application to the front means.
///
/// `NSRunningApplication.activate` returns false when macOS refuses to bring the application
/// forward, which does not mean the process is gone. Only a process that no longer runs is reported
/// as not running, so an entry whose window still exists is never marked unavailable because the
/// application did not come to the front.
enum WindowActivationFrontPolicy {
    static func error(activateSucceeded: Bool, isProcessAlive: Bool) -> WindowServiceError? {
        guard !isProcessAlive else { return nil }
        return .processNotRunning
    }
}
