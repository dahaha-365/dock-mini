import Foundation

/// Whether a process identifier currently belongs to a running process.
///
/// `NSRunningApplication(processIdentifier:)` can return nil for a process that runs, so liveness
/// uses the POSIX zero-signal probe instead. `kill(pid, 0)` performs no signal delivery: success or
/// `EPERM` (the process exists but is not ours to signal) means it is alive, and only `ESRCH` means
/// no process carries the identifier. Identifiers of 0 or less are process groups for `kill`, so
/// they never mean one process. The call is thread safe, so every liveness check in the app shares
/// this one answer.
enum ProcessLiveness {
    static func isAlive(_ processIdentifier: Int32) -> Bool {
        guard processIdentifier > 0 else { return false }
        if kill(pid_t(processIdentifier), 0) == 0 {
            return true
        }
        return errno != ESRCH
    }
}
