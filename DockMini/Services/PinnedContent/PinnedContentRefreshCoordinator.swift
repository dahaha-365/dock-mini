import Foundation

/// Drives when a pinned-content refresh pass runs.
///
/// The coordinator owns the refresh *mechanics*: the minimum-interval/stale throttling policy,
/// coalescing of requests that arrive while a pass is running into one follow-up pass, the
/// completion callbacks, and the slow cadence used only while the dock panel stays visible. The
/// actual work of enumerating windows and mutating pinned entries stays in the injected `pass`,
/// keeping this type free of window-system dependencies and fully unit-testable.
@MainActor
final class PinnedContentRefreshCoordinator {
    /// Runs one refresh pass. It returns whether the content should stay marked stale, i.e. an
    /// entry is still waiting for a window its application has not created yet.
    private let pass: () async -> Bool

    private var isStale = true
    private var isRefreshing = false
    private var refreshRequested = false
    private var completions: [() -> Void] = []
    private var lastRefresh: Date?
    private var cadenceTask: Task<Void, Never>?
    private let cadenceInterval: Duration
    private let now: () -> Date

    init(
        cadenceInterval: Duration = .seconds(10),
        now: @escaping () -> Date = Date.init,
        pass: @escaping () async -> Bool
    ) {
        self.cadenceInterval = cadenceInterval
        self.now = now
        self.pass = pass
    }

    /// Marks the content stale, for example after a workspace change, so the next request runs even
    /// inside the minimum interval.
    func markStale() {
        isStale = true
    }

    /// Requests a refresh, throttled by the policy unless `force` is set. A request while a pass is
    /// running is served by exactly one follow-up pass afterwards.
    func refresh(force: Bool = false, completion: (() -> Void)? = nil) {
        let current = now()
        guard force || PinnedContentRefreshPolicy.shouldRefresh(
            isStale: isStale,
            lastRefresh: lastRefresh,
            now: current
        ) else {
            completion?()
            return
        }
        if let completion {
            completions.append(completion)
        }
        refreshRequested = true
        guard !isRefreshing else { return }
        isRefreshing = true
        refreshRequested = false
        Task { @MainActor [weak self] in
            await self?.runPass()
        }
    }

    private func runPass() async {
        let staysStale = await pass()
        lastRefresh = now()
        isStale = staysStale
        isRefreshing = false
        let pending = completions
        completions.removeAll()
        pending.forEach { $0() }
        if refreshRequested {
            refreshRequested = false
            refresh(force: true)
        }
    }

    /// Starts the slow refresh cadence while the panel is visible.
    func startCadence() {
        guard cadenceTask == nil else { return }
        cadenceTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: self?.cadenceInterval ?? .seconds(10))
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                self.refresh()
            }
        }
    }

    func stopCadence() {
        cadenceTask?.cancel()
        cadenceTask = nil
    }

    func shutdown() {
        stopCadence()
    }

    deinit {
        // An explicit shutdown() is still the owner's contract; this is a backstop for the cadence.
        cadenceTask?.cancel()
    }

    // MARK: Test-only introspection

    #if DEBUG
    var testIsStale: Bool { isStale }
    var testIsRefreshing: Bool { isRefreshing }
    var testHasCadence: Bool { cadenceTask != nil }
    #endif
}
