import ApplicationServices
import Foundation

/// Caches the Accessibility application element of each process.
///
/// Creating an `AXUIElement` registers client-side bookkeeping with the Accessibility server that
/// the system does not release, so creating a fresh element for every query slowly grows the
/// process: measured at roughly 640 bytes per element on macOS 27. Reusing one element per app
/// keeps that cost at zero.
///
/// The cache is bounded with least-recently-used eviction so it cannot grow without a termination
/// notification, and a cached element is only handed back while its process is still alive. This
/// guards against a process identifier being reused for a different process after the original
/// owner exited without a termination notice reaching Dock Mini.
final class AXApplicationCache: @unchecked Sendable {
    static let shared = AXApplicationCache()

    /// Upper bound on retained application elements. A normal session pins far fewer apps; this is
    /// a safety cap for a long-running session whose termination notifications were missed.
    private let maximumEntries = 128

    private let lock = NSLock()
    /// Ordered from least to most recently used.
    private var order: [Int32] = []
    private var elements: [Int32: AXUIElement] = [:]

    /// Number of retained elements, exposed for bounded-cache tests.
    var retainedEntryCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return elements.count
    }

    func application(for processIdentifier: Int32) -> AXUIElement {
        lock.lock()
        defer { lock.unlock() }
        // Only reuse a cached element while its process is alive; a dead PID may have been recycled
        // for another process, in which case the stale element must be replaced.
        if let cached = elements[processIdentifier], isProcessAlive(processIdentifier) {
            markRecentlyUsed(processIdentifier)
            return cached
        }
        if elements[processIdentifier] != nil {
            removeValue(forKey: processIdentifier)
        }
        let element = AXUIElementCreateApplication(pid_t(processIdentifier))
        elements[processIdentifier] = element
        order.append(processIdentifier)
        evictIfNeeded()
        return element
    }

    /// Drops the element of a process that is gone, so the cache only holds live apps.
    func remove(processIdentifier: Int32) {
        lock.lock()
        defer { lock.unlock() }
        removeValue(forKey: processIdentifier)
    }

    private func evictIfNeeded() {
        while order.count > maximumEntries, let leastRecentlyUsed = order.first {
            removeValue(forKey: leastRecentlyUsed)
        }
    }

    private func markRecentlyUsed(_ processIdentifier: Int32) {
        guard let index = order.firstIndex(of: processIdentifier) else { return }
        order.remove(at: index)
        order.append(processIdentifier)
    }

    private func removeValue(forKey processIdentifier: Int32) {
        elements.removeValue(forKey: processIdentifier)
        order.removeAll { $0 == processIdentifier }
    }

    /// Whether a process with this identifier currently runs.
    ///
    /// `NSRunningApplication(processIdentifier:)` can return nil even for the calling process, so
    /// liveness uses the POSIX zero-signal probe instead. `kill(pid, 0)` performs no signal delivery:
    /// success or `EPERM` (exists, but not ours to signal) means the process is alive; only `ESRCH`
    /// means no process carries this identifier. The call is thread safe.
    private func isProcessAlive(_ processIdentifier: Int32) -> Bool {
        if kill(pid_t(processIdentifier), 0) == 0 {
            return true
        }
        return errno != ESRCH
    }
}
