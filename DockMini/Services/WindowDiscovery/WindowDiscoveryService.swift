import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class WindowDiscoveryService: WindowDiscovering {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "window-discovery")

    func visibleWindowCandidates() async throws -> [WindowCandidate] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        return rows.compactMap(makeCandidate(from:))
    }

    func frontmostWindowCandidate(processIdentifier: Int32, excludingProcessID: Int32) -> WindowCandidate? {
        guard processIdentifier != excludingProcessID,
              AXIsProcessTrusted()
        else { return nil }
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        guard rows.compactMap(makeCandidate(from:)).contains(where: {
            $0.processIdentifier == processIdentifier && $0.processIdentifier != excludingProcessID
        }) else { return nil }
        let app = AXUIElementCreateApplication(pid_t(processIdentifier))
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            var windowReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(app, attribute as CFString, &windowReference) == .success,
                  let windowReference,
                  CFGetTypeID(windowReference) == AXUIElementGetTypeID()
            else { continue }
            let window = unsafeBitCast(windowReference, to: AXUIElement.self)
            guard let bounds = accessibilityBounds(of: window) else { continue }
            let title = accessibilityTitle(of: window)
            if let candidate = candidates(
                forAccessibilityBounds: bounds,
                title: title,
                processIdentifier: processIdentifier
            ) {
                return candidate
            }
        }
        return nil
    }

    func allSessionWindowCandidates() async throws -> [WindowCandidate] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }
        return rows.compactMap(makeCandidate(from:))
    }

    /// Uses the app's Accessibility standard-window count when available, mapping each entry to a distinct
    /// real-sized CoreGraphics window. Falls back to all real-sized app windows if Accessibility is unavailable.
    func reattachableWindowCandidates(bundleIdentifier: String) -> [WindowCandidate] {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return [] }
        let realWindows = rows.compactMap(makeCandidate(from:)).filter {
            $0.bundleIdentifier == bundleIdentifier && WindowReattachmentResolver.isRealWindow($0)
        }
        guard AXIsProcessTrusted() else {
            return WindowReattachmentResolver.foregroundFirst(realWindows)
        }

        var choices: [WindowCandidate] = []
        for processIdentifier in Set(realWindows.map(\.processIdentifier)) {
            let processWindows = realWindows.filter { $0.processIdentifier == processIdentifier }
            let frames = standardWindowFrames(processIdentifier: processIdentifier)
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
        let hitCandidates = rows.compactMap(makeHitTestCandidate(from:)).filter {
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
            AXUIElementCreateApplication(pid_t(processIdentifier)),
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success, let windows = windowsReference as? [AXUIElement] else { return [] }
        return windows.compactMap { window -> CGRect? in
            var subroleReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleReference) == .success,
                  (subroleReference as? String) == (kAXStandardWindowSubrole as String)
            else { return nil }
            return accessibilityBounds(of: window)
        }
    }

    func isCurrent(_ candidate: WindowCandidate) -> Bool {
        currentCandidate(matching: candidate) != nil
    }

    func liveTitle(for candidate: WindowCandidate) -> String? {
        guard AXIsProcessTrusted() else { return nil }
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            AXUIElementCreateApplication(pid_t(candidate.processIdentifier)),
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success, let windows = windowsReference as? [AXUIElement] else { return nil }
        let matches = windows.filter { window in
            accessibilityBounds(of: window).map { WindowCandidateResolver.boundsMatch($0, candidate.bounds) } ?? false
        }
        // Several windows with the same frame cannot be told apart by frame, so no title is reported for them.
        guard matches.count == 1 else { return nil }
        return accessibilityTitle(of: matches[0])
    }

    func currentCandidate(matching candidate: WindowCandidate) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        let current = rows.compactMap(makeCandidate(from:))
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
        let current = rows.compactMap(makeCandidate(from:))
        guard let currentCandidate = WindowCandidateResolver.matchingRuntimeIdentity(of: candidate, among: current) else {
            return nil
        }
        let app = AXUIElementCreateApplication(pid_t(candidate.processIdentifier))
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
        let start = accessibilityBounds(of: window)?.origin ?? target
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

    private func makeCandidate(from row: [String: Any]) -> WindowCandidate? {
        guard let candidate = makeHitTestCandidate(from: row),
              candidate.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              NSRunningApplication(processIdentifier: pid_t(candidate.processIdentifier))?.bundleIdentifier != nil
        else { return nil }
        return candidate
    }

    private func makeHitTestCandidate(from row: [String: Any]) -> WindowCandidate? {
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
        let bundleID = NSRunningApplication(processIdentifier: pid_t(processID))?.bundleIdentifier ?? ""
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

    private func accessibilityBounds(of element: AXUIElement) -> CGRect? {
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

    private func accessibilityTitle(of element: AXUIElement) -> String? {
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
        guard let bounds = accessibilityBounds(of: element) else { return nil }
        return WindowCandidateResolver.uniqueCandidate(
            processIdentifier: processIdentifier,
            bounds: bounds,
            title: accessibilityTitle(of: element),
            among: candidates
        )
    }

    private func candidates(forAccessibilityBounds bounds: CGRect, title: String?, processIdentifier: Int32) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        let current = rows.compactMap(makeCandidate(from:)).filter { $0.processIdentifier == processIdentifier }
        return WindowCandidateResolver.uniqueCandidate(
            processIdentifier: processIdentifier,
            bounds: bounds,
            title: title,
            among: current
        )
    }

    private func accessibilityElement(from value: CFTypeRef) -> AXUIElement? {
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private func accessibilityValue(from value: CFTypeRef) -> AXValue? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXValue.self)
    }
}
