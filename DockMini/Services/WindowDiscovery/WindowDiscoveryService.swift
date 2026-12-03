import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class WindowDiscoveryService: WindowDiscovering {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "window-discovery")
    private let axApplicationCache: AXApplicationCache

    init(axApplicationCache: AXApplicationCache = .shared) {
        self.axApplicationCache = axApplicationCache
    }

    func visibleWindowCandidates() async throws -> [WindowCandidate] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        return Self.makeCandidates(from: rows)
    }

    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) -> WindowCandidate? {
        guard processIdentifier != excludingProcessID,
              AXIsProcessTrusted()
        else { return nil }
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        // Enumerate once and reuse this snapshot for the contains check and every AX match, instead
        // of copying the whole on-screen window list again per focused/main window attribute.
        let onScreenCandidates = Self.makeCandidates(from: rows)
        guard onScreenCandidates.contains(where: {
            $0.processIdentifier == processIdentifier && $0.processIdentifier != excludingProcessID
        }) else { return nil }
        let app = axApplicationCache.application(for: processIdentifier)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            var windowReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, attribute as CFString, &windowReference) == .success,
                  let windowReference,
                  CFGetTypeID(windowReference) == AXUIElementGetTypeID()
            else { continue }
            let window = unsafeBitCast(windowReference, to: AXUIElement.self)
            guard let bounds = Self.accessibilityBounds(of: window) else { continue }
            let title = Self.accessibilityTitle(of: window)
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

    func allSessionWindowCandidates() async throws -> [WindowCandidate] {
        // Enumerating the session and resolving bundle identifiers touches CoreGraphics and
        // LaunchServices, which can block. Run that work off the main actor so a visible panel's
        // refresh never stalls the UI; the value-type candidates are returned across actors safely.
        await Task.detached(priority: .userInitiated) {
            Self.enumerateAllWindowCandidates()
        }.value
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
            guard let candidate = makeHitTestCandidate(from: row, bundleIdentifiers: &bundleIdentifiers),
                  candidate.processIdentifier != ownProcessIdentifier,
                  !candidate.bundleIdentifier.isEmpty
            else { return nil }
            return candidate
        }
    }

    /// Every window of the session in one enumeration. A refresh pass matches all pinned windows
    /// against this list instead of enumerating once per pinned window.
    func allWindowCandidates() -> [WindowCandidate] {
        Self.enumerateAllWindowCandidates()
    }

    /// One snapshot of the session's windows plus the real windows of the requested apps.
    func windowSnapshot(forBundleIdentifiers bundleIdentifiers: [String]) -> WindowRefreshSnapshot {
        let allCandidates = allWindowCandidates()
        var snapshot = WindowRefreshSnapshot(allCandidates: allCandidates)
        var accessibilityFrames: [Int32: [CGRect]] = [:]
        for bundleIdentifier in bundleIdentifiers {
            snapshot.reattachableByBundleIdentifier[bundleIdentifier] = reattachableCandidates(
                for: bundleIdentifier,
                among: allCandidates,
                accessibilityFrames: &accessibilityFrames
            )
        }
        return snapshot
    }

    /// Uses the app's Accessibility standard-window count when available, mapping each entry to a distinct
    /// real-sized CoreGraphics window. Falls back to all real-sized app windows if Accessibility is unavailable.
    func reattachableWindowCandidates(bundleIdentifier: String) -> [WindowCandidate] {
        let allCandidates = allWindowCandidates()
        var accessibilityFrames: [Int32: [CGRect]] = [:]
        return reattachableCandidates(
            for: bundleIdentifier,
            among: allCandidates,
            accessibilityFrames: &accessibilityFrames
        )
    }

    private func reattachableCandidates(
        for bundleIdentifier: String,
        among allCandidates: [WindowCandidate],
        accessibilityFrames: inout [Int32: [CGRect]]
    ) -> [WindowCandidate] {
        let realWindows = allCandidates.filter {
            $0.bundleIdentifier == bundleIdentifier && WindowReattachmentResolver.isRealWindow($0)
        }
        guard AXIsProcessTrusted() else {
            return WindowReattachmentResolver.foregroundFirst(realWindows)
        }

        var choices: [WindowCandidate] = []
        for processIdentifier in Set(realWindows.map(\.processIdentifier)) {
            let processWindows = realWindows.filter { $0.processIdentifier == processIdentifier }
            let frames: [CGRect]
            if let cached = accessibilityFrames[processIdentifier] {
                frames = cached
            } else {
                frames = standardWindowFrames(processIdentifier: processIdentifier)
                accessibilityFrames[processIdentifier] = frames
            }
            guard !frames.isEmpty else {
                choices += processWindows
                continue
            }
            choices += WindowReattachmentResolver.standardWindowCandidates(
                matching: frames,
                among: processWindows
            )
        }
        return WindowReattachmentResolver.foregroundFirst(choices)
    }

    func candidate(at point: CGPoint, excludingProcessID: Int32) -> WindowCandidate? {
        guard AXIsProcessTrusted(),
              let rows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        // Front-to-back. The first window whose frame is one of its app's standard windows is the dragged window:
        // overlays (common in Chrome) are skipped, and helper processes that host web content are irrelevant.
        var bundleIdentifiers: [Int32: String] = [:]
        let hitCandidates = rows.compactMap { Self.makeHitTestCandidate(from: $0, bundleIdentifiers: &bundleIdentifiers) }.filter {
            $0.processIdentifier != excludingProcessID &&
                !$0.bundleIdentifier.isEmpty &&
                $0.bounds.contains(point)
        }
        guard let frontmost = hitCandidates.first else {
            logger.notice("Drag origin has no on-screen window; hit candidates: 0")
            return nil
        }
        var frameCache: [Int32: [CGRect]] = [:]
        func frames(for processIdentifier: Int32) -> [CGRect] {
            if let cached = frameCache[processIdentifier] { return cached }
            let frames = standardWindowFrames(processIdentifier: processIdentifier)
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
        logger.notice("Drag origin rejected: hit windows \(hitCandidates.count, privacy: .public), standard frames \(frames(for: frontmost.processIdentifier).count, privacy: .public)")
        return nil
    }

    /// Frames of title-bar Accessibility standard windows. This is an app-provided list, not a direct query
    /// of Mission Control; apps may omit windows or report frames that differ slightly from CoreGraphics.
    private func standardWindowFrames(processIdentifier: Int32) -> [CGRect] {
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            axApplicationCache.application(for: processIdentifier),
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success, let windows = windowsReference as? [AXUIElement] else { return [] }
        return windows.compactMap { window -> CGRect? in
            var subroleReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleReference) == .success,
                  (subroleReference as? String) == (kAXStandardWindowSubrole as String)
            else { return nil }
            return Self.accessibilityBounds(of: window)
        }
    }

    func isCurrent(_ candidate: WindowCandidate) -> Bool {
        currentCandidate(matching: candidate) != nil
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

    func currentCandidate(matching candidate: WindowCandidate) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        let current = Self.makeCandidates(from: rows)
        return WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: current)
    }

    func restoreWindowPosition(_ candidate: WindowCandidate) async -> Bool {
        guard let window = resolveWindow(for: candidate) else { return false }
        return await animateWindow(window, to: candidate.bounds.origin)
    }

    private func resolveWindow(for candidate: WindowCandidate) -> AXUIElement? {
        guard AXIsProcessTrusted(),
              let rows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let current = Self.makeCandidates(from: rows)
        guard let currentCandidate = WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: current) else {
            return nil
        }
        let app = axApplicationCache.application(for: candidate.processIdentifier)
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

    private func animateWindow(_ window: AXUIElement, to target: CGPoint) async -> Bool {
        // AX positions use the same global top-left coordinate space as CGWindow bounds, not AppKit's bottom-left space.
        let start = Self.accessibilityBounds(of: window)?.origin ?? target
        for position in WindowRestoreAnimation.positions(from: start, to: target, frameCount: WindowRestoreAnimation.frameCount) {
            guard setPosition(position, of: window) else { return false }
            try? await Task.sleep(for: WindowRestoreAnimation.frameDelay)
        }
        return true
    }

    private func setPosition(_ position: CGPoint, of window: AXUIElement) -> Bool {
        var framePosition = position
        guard let value = AXValueCreate(.cgPoint, &framePosition) else { return false }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    }

    func isProcessRunning(_ processIdentifier: Int32) -> Bool {
        NSRunningApplication(processIdentifier: pid_t(processIdentifier)) != nil
    }

    func isApplicationRunning(bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private nonisolated static func makeCandidates(from rows: [[String: Any]]) -> [WindowCandidate] {
        var bundleIdentifiers: [Int32: String] = [:]
        return rows.compactMap { makeCandidate(from: $0, bundleIdentifiers: &bundleIdentifiers) }
    }

    private nonisolated static func makeCandidate(from row: [String: Any], bundleIdentifiers: inout [Int32: String]) -> WindowCandidate? {
        guard let candidate = makeHitTestCandidate(from: row, bundleIdentifiers: &bundleIdentifiers),
              candidate.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !candidate.bundleIdentifier.isEmpty
        else { return nil }
        return candidate
    }

    private nonisolated static func makeHitTestCandidate(from row: [String: Any], bundleIdentifiers: inout [Int32: String]) -> WindowCandidate? {
        guard
            let number = row[kCGWindowNumber as String] as? NSNumber,
            let pid = row[kCGWindowOwnerPID as String] as? NSNumber,
            let owner = row[kCGWindowOwnerName as String] as? String,
            let layer = row[kCGWindowLayer as String] as? NSNumber,
            layer.intValue == 0,
            let alpha = row[kCGWindowAlpha as String] as? NSNumber,
            alpha.doubleValue > 0,
            let boundsDictionary = row[kCGWindowBounds as String] as? NSDictionary
        else { return nil }
        let processID = pid.int32Value
        guard processID > 0 else { return nil }
        // One running-application lookup per process instead of one per window.
        let bundleID: String
        if let cached = bundleIdentifiers[processID] {
            bundleID = cached
        } else {
            bundleID = NSRunningApplication(processIdentifier: pid_t(processID))?.bundleIdentifier ?? ""
            bundleIdentifiers[processID] = bundleID
        }
        var bounds = CGRect.zero
        guard CGRectMakeWithDictionaryRepresentation(boundsDictionary as CFDictionary, &bounds),
              bounds.width > 1,
              bounds.height > 1
        else { return nil }
        return WindowCandidate(
            windowID: number.uint32Value,
            processIdentifier: processID,
            bundleIdentifier: bundleID,
            title: row[kCGWindowName as String] as? String,
            ownerName: owner,
            bounds: bounds,
            isOnScreen: (row[kCGWindowIsOnscreen as String] as? Bool) ?? false
        )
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
    private func accessibilityIdentity(
        _ element: AXUIElement,
        processIdentifier: Int32,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        guard let bounds = Self.accessibilityBounds(of: element) else { return nil }
        return WindowCandidateResolver.uniqueCandidate(
            processIdentifier: processIdentifier,
            bounds: bounds,
            title: Self.accessibilityTitle(of: element),
            among: candidates
        )
    }
}
