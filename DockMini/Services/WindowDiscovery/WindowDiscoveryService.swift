import AppKit
import ApplicationServices
import CoreGraphics
import os

private let windowDiscoveryLogger = Logger(subsystem: "com.dockmini.app", category: "window-discovery")

@MainActor
final class WindowDiscoveryService: WindowDiscovering {
    private let axApplicationCache: AXApplicationCache

    init(axApplicationCache: AXApplicationCache = .shared) {
        self.axApplicationCache = axApplicationCache
    }

    func allSessionWindowCandidates() async throws -> [WindowCandidate] {
        // Enumerating the session and resolving bundle identifiers touches CoreGraphics and
        // LaunchServices, which can block. Run that work off the main actor so a visible panel's
        // refresh never stalls the UI; the value-type candidates are returned across actors safely.
        await Task.detached(priority: .userInitiated) {
            Self.enumerateAllWindowCandidates()
        }.value
    }

    /// The window the application currently has in front. The window list and the Accessibility
    /// attributes of the application are read off the main actor.
    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) async -> WindowCandidate? {
        let cache = axApplicationCache
        return await Task.detached(priority: .userInitiated) {
            Self.frontmostWindowCandidate(
                processIdentifier: processIdentifier,
                excludingProcessID: excludingProcessID,
                using: cache
            )
        }.value
    }

    private nonisolated static func frontmostWindowCandidate(
        processIdentifier: Int32,
        excludingProcessID: Int32,
        using cache: AXApplicationCache
    ) -> WindowCandidate? {
        guard processIdentifier != excludingProcessID,
              AXIsProcessTrusted()
        else { return nil }
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        // Enumerate once and reuse this snapshot for the contains check and every AX match, instead
        // of copying the whole on-screen window list again per focused/main window attribute.
        let onScreenCandidates = WindowListMapper.candidates(from: rows)
        guard onScreenCandidates.contains(where: {
            $0.processIdentifier == processIdentifier && $0.processIdentifier != excludingProcessID
        }) else { return nil }
        let app = cache.application(for: processIdentifier)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            var windowReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, attribute as CFString, &windowReference) == .success,
                  let windowReference,
                  CFGetTypeID(windowReference) == AXUIElementGetTypeID()
            else { continue }
            let window = unsafeBitCast(windowReference, to: AXUIElement.self)
            guard let bounds = accessibilityBounds(of: window) else { continue }
            let title = accessibilityTitle(of: window)
            if let candidate = WindowCandidateResolver.uniqueCandidate(
                processIdentifier: processIdentifier,
                bounds: bounds,
                title: title,
                among: onScreenCandidates.filter { $0.processIdentifier == processIdentifier }
            ) {
                return candidate
            }
        }
        return nil
    }

    /// Enumerates every session window off the main actor. It depends only on thread-safe
    /// CoreGraphics and `NSRunningApplication` calls, so it is safe to run on a detached task.
    private nonisolated static func enumerateAllWindowCandidates() -> [WindowCandidate] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return [] }
        var bundleIdentifiers: [Int32: String] = [:]
        let ownProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        return rows.compactMap { row -> WindowCandidate? in
            guard let candidate = WindowListMapper.hitTestCandidate(from: row, bundleIdentifiers: &bundleIdentifiers),
                  candidate.processIdentifier != ownProcessIdentifier,
                  !candidate.bundleIdentifier.isEmpty
            else { return nil }
            return candidate
        }
    }

    /// One snapshot of the session's windows plus the real windows of the requested apps.
    ///
    /// This is the only entry point that enumerates the session for a refresh or a reattachment. The
    /// enumeration and the Accessibility lookups that map app windows to real windows run off the main
    /// actor, so revealing the panel or opening the menu never stalls the UI.
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) async -> WindowRefreshSnapshot {
        let cache = axApplicationCache
        return await Task.detached(priority: .userInitiated) {
            Self.windowSnapshot(forBundleIdentifiers: bundleIdentifiers, using: cache)
        }.value
    }

    private nonisolated static func windowSnapshot(
        forBundleIdentifiers bundleIdentifiers: [String],
        using cache: AXApplicationCache
    ) -> WindowRefreshSnapshot {
        let allCandidates = enumerateAllWindowCandidates()
        var snapshot = WindowRefreshSnapshot(allCandidates: allCandidates)
        var accessibilityWindows: [Int32: [AccessibilityWindowFrame]] = [:]
        for bundleIdentifier in bundleIdentifiers {
            snapshot.reattachableByBundleIdentifier[bundleIdentifier] = reattachableCandidates(
                for: bundleIdentifier,
                among: allCandidates,
                accessibilityWindows: &accessibilityWindows,
                using: cache
            )
        }
        return snapshot
    }

    /// Offers the windows an application really presents: its Accessibility standard windows, with
    /// Stage Manager strip thumbnails paired to their real window. A CoreGraphics window without an
    /// Accessibility standard window cannot be raised when it is clicked later, so it is not offered.
    /// Falls back to real-sized app windows only when Accessibility is unavailable.
    private nonisolated static func reattachableCandidates(
        for bundleIdentifier: String,
        among allCandidates: [WindowCandidate],
        accessibilityWindows: inout [Int32: [AccessibilityWindowFrame]],
        using cache: AXApplicationCache
    ) -> [WindowCandidate] {
        let bundleWindows = allCandidates.filter { $0.bundleIdentifier == bundleIdentifier }
        let processIdentifiers = Set(bundleWindows.map(\.processIdentifier))
        guard AXIsProcessTrusted() else {
            let realWindows = bundleWindows.filter(WindowReattachmentResolver.isRealWindow)
            return WindowReattachmentResolver.reattachmentCandidates(
                among: realWindows,
                accessibilityWindows: nil
            )
        }

        var choices: [WindowCandidate] = []
        for processIdentifier in processIdentifiers {
            let processWindows = bundleWindows.filter { $0.processIdentifier == processIdentifier }
            let standardWindows: [AccessibilityWindowFrame]
            if let cached = accessibilityWindows[processIdentifier] {
                standardWindows = cached
            } else {
                standardWindows = AccessibilityWindowReader.readStandardWindows(
                    processIdentifier: processIdentifier,
                    using: cache
                )
                accessibilityWindows[processIdentifier] = standardWindows
            }
            choices += WindowReattachmentResolver.reattachmentCandidates(
                among: processWindows,
                accessibilityWindows: standardWindows
            )
        }
        return WindowReattachmentResolver.foregroundFirst(choices)
    }

    /// The window a drag started on.
    ///
    /// The caller resolves the origin while a drag is in flight, and the window under the pointer belongs
    /// to another process that may be busy. Enumerating the window list and asking that process for its
    /// Accessibility windows therefore runs off the main actor, so neither the pointer nor the event tap waits.
    func candidate(at point: CGPoint, excludingProcessID: Int32) async -> WindowCandidate? {
        let cache = axApplicationCache
        return await Task.detached(priority: .userInitiated) {
            Self.resolveCandidate(at: point, excludingProcessID: excludingProcessID, using: cache)
        }.value
    }

    private nonisolated static func resolveCandidate(
        at point: CGPoint,
        excludingProcessID: Int32,
        using cache: AXApplicationCache
    ) -> WindowCandidate? {
        guard AXIsProcessTrusted(),
              let rows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        // Front-to-back. The first window whose frame is one of its app's standard windows is the dragged window:
        // overlays (common in Chrome) are skipped, and helper processes that host web content are irrelevant.
        var bundleIdentifiers: [Int32: String] = [:]
        let hitCandidates = rows.compactMap { WindowListMapper.hitTestCandidate(from: $0, bundleIdentifiers: &bundleIdentifiers) }.filter {
            $0.processIdentifier != excludingProcessID &&
                !$0.bundleIdentifier.isEmpty &&
                $0.bounds.contains(point)
        }
        guard let frontmost = hitCandidates.first else {
            windowDiscoveryLogger.notice("Drag origin has no on-screen window; hit candidates: 0")
            return nil
        }
        var frameCache: [Int32: [CGRect]] = [:]
        func frames(for processIdentifier: Int32) -> [CGRect] {
            if let cached = frameCache[processIdentifier] { return cached }
            let frames = standardWindowFrames(processIdentifier: processIdentifier, using: cache)
            frameCache[processIdentifier] = frames
            return frames
        }
        if let match = hitCandidates.first(where: { candidate in
            frames(for: candidate.processIdentifier).contains { WindowCandidateResolver.boundsMatch($0, candidate.bounds) }
        }) {
            return match
        }
        // Some apps expose no standard windows through Accessibility. Accept the window only when it is the sole
        // window of its process at this point, so the identity stays unambiguous.
        let sameProcessHits = hitCandidates.filter { $0.processIdentifier == frontmost.processIdentifier }
        if frames(for: frontmost.processIdentifier).isEmpty, sameProcessHits.count == 1 {
            return frontmost
        }
        windowDiscoveryLogger.notice("Drag origin rejected: hit windows \(hitCandidates.count, privacy: .public), standard frames \(frames(for: frontmost.processIdentifier).count, privacy: .public)")
        return nil
    }

    /// Frames of title-bar Accessibility standard windows. This is an app-provided list, not a direct query
    /// of Mission Control; apps may omit windows or report frames that differ slightly from CoreGraphics.
    private nonisolated static func standardWindowFrames(
        processIdentifier: Int32,
        using cache: AXApplicationCache
    ) -> [CGRect] {
        AccessibilityWindowReader.readStandardWindows(
            processIdentifier: processIdentifier,
            using: cache
        ).map(\.frame)
    }

    /// Whether the runtime window tuple is still current. The session window list is read off the main actor,
    /// so a drop that validates a window never blocks the pointer or the panel.
    func isCurrent(_ candidate: WindowCandidate) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            Self.currentCandidate(matching: candidate) != nil
        }.value
    }

    private nonisolated static func currentCandidate(matching candidate: WindowCandidate) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        let current = WindowListMapper.candidates(from: rows)
        return WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: current)
    }

    func liveTitle(for candidate: WindowCandidate) async -> String? {
        guard AXIsProcessTrusted() else { return nil }
        let cache = axApplicationCache
        // The Accessibility round trip costs tens of milliseconds per app, so it runs off the main actor.
        return await Task.detached(priority: .userInitiated) {
            Self.accessibilityTitle(
                processIdentifier: candidate.processIdentifier,
                bounds: candidate.bounds,
                using: cache
            )
        }.value
    }

    private nonisolated static func accessibilityTitle(
        processIdentifier: Int32,
        bounds: CGRect,
        using cache: AXApplicationCache
    ) -> String? {
        guard AXIsProcessTrusted() else { return nil }
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            cache.application(for: processIdentifier),
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success, let windows = windowsReference as? [AXUIElement] else { return nil }
        let matches = windows.filter { window in
            Self.accessibilityBounds(of: window).map { WindowCandidateResolver.boundsMatch($0, bounds) } ?? false
        }
        // Several windows with the same frame cannot be told apart by frame, so no title is reported for them.
        guard matches.count == 1 else { return nil }
        return Self.accessibilityTitle(of: matches[0])
    }

    /// Moves the exact window back to where a drag started. Resolving the Accessibility window and animating
    /// it both message the owning application, so the whole restore runs off the main actor.
    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool {
        let cache = axApplicationCache
        return await Task.detached(priority: .userInitiated) {
            await Self.restoreWindowPosition(candidate, using: cache)
        }.value
    }

    private nonisolated static func restoreWindowPosition(
        _ candidate: WindowCandidate,
        using cache: AXApplicationCache
    ) async -> Bool {
        guard let window = resolveWindow(for: candidate, using: cache) else { return false }
        return await animateWindow(window, to: candidate.bounds.origin)
    }

    private nonisolated static func resolveWindow(
        for candidate: WindowCandidate,
        using cache: AXApplicationCache
    ) -> AXUIElement? {
        guard AXIsProcessTrusted(),
              let rows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let current = WindowListMapper.candidates(from: rows)
        guard let currentCandidate = WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: current) else {
            return nil
        }
        let app = cache.application(for: candidate.processIdentifier)
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windowsReference) == .success,
              let windows = windowsReference as? [AXUIElement]
        else { return nil }
        let matches = windows.filter { element in
            accessibilityIdentity(
                element,
                processIdentifier: candidate.processIdentifier,
                among: current
            )?.matchesRuntimeIdentity(of: currentCandidate) == true
        }
        guard matches.count == 1 else { return nil }
        return matches.first
    }

    private nonisolated static func animateWindow(_ window: AXUIElement, to target: CGPoint) async -> Bool {
        // AX positions use the same global top-left coordinate space as CGWindow bounds, not AppKit's bottom-left space.
        let start = accessibilityBounds(of: window)?.origin ?? target
        for position in WindowRestoreAnimation.positions(from: start, to: target, frameCount: WindowRestoreAnimation.frameCount) {
            guard setPosition(position, of: window) else { return false }
            try? await Task.sleep(for: WindowRestoreAnimation.frameDelay)
        }
        return true
    }

    private nonisolated static func setPosition(_ position: CGPoint, of window: AXUIElement) -> Bool {
        var framePosition = position
        guard let value = AXValueCreate(.cgPoint, &framePosition) else { return false }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    }

    /// Whether a process with this identifier currently runs. The shared POSIX probe answers this,
    /// because `NSRunningApplication` can return nil for a process that runs.
    func isProcessRunning(_ processIdentifier: Int32) -> Bool {
        ProcessLiveness.isAlive(processIdentifier)
    }

    func isApplicationRunning(bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private nonisolated static func accessibilityBounds(of element: AXUIElement) -> CGRect? {
        var positionReference: CFTypeRef?
        var sizeReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionReference) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeReference) == .success,
              let positionReference,
              let sizeReference,
              CFGetTypeID(positionReference) == AXValueGetTypeID(),
              CFGetTypeID(sizeReference) == AXValueGetTypeID()
        else { return nil }
        let positionValue = unsafeBitCast(positionReference, to: AXValue.self)
        let sizeValue = unsafeBitCast(sizeReference, to: AXValue.self)
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    private nonisolated static func accessibilityTitle(of element: AXUIElement) -> String? {
        var reference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &reference) == .success else { return nil }
        return reference as? String
    }

    /// Accessibility positions use the same global top-left space as CoreGraphics window bounds, so they are compared
    /// directly. Titles are optional: without Screen Recording, CoreGraphics hides other apps' titles.
    private nonisolated static func accessibilityIdentity(
        _ element: AXUIElement,
        processIdentifier: Int32,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        guard let bounds = accessibilityBounds(of: element) else { return nil }
        return WindowCandidateResolver.uniqueCandidate(
            processIdentifier: processIdentifier,
            bounds: bounds,
            title: accessibilityTitle(of: element),
            among: candidates
        )
    }
}
