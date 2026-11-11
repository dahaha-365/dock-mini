import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class WindowDiscoveryService: WindowDiscovering {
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

    /// Windows of an app that Mission Control lists: Accessibility standard windows (including minimized and
    /// other-space windows), matched to their CoreGraphics window IDs. Falls back to real-sized CG windows
    /// when Accessibility is not trusted.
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

        var result: [WindowCandidate] = []
        for processIdentifier in Set(realWindows.map(\.processIdentifier)) {
            var windowsReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                AXUIElementCreateApplication(pid_t(processIdentifier)),
                kAXWindowsAttribute as CFString,
                &windowsReference
            ) == .success, let windows = windowsReference as? [AXUIElement] else { continue }
            let standardFrames = windows.compactMap { window -> CGRect? in
                var subroleReference: CFTypeRef?
                guard AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subroleReference) == .success,
                      (subroleReference as? String) == (kAXStandardWindowSubrole as String)
                else { return nil }
                return accessibilityBounds(of: window)
            }
            result += WindowReattachmentResolver.standardWindowCandidates(
                matching: standardFrames,
                among: realWindows.filter { $0.processIdentifier == processIdentifier }
            )
        }
        return WindowReattachmentResolver.foregroundFirst(result)
    }

    func candidate(at point: CGPoint, excludingProcessID: Int32) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }

        let candidatesForHitTest = rows.compactMap(makeHitTestCandidate(from:))
        guard let accessibilityHit = accessibilityHit(at: point),
              accessibilityHit.processIdentifier != excludingProcessID
        else { return nil }
        let processCandidates = candidatesForHitTest.filter {
            $0.processIdentifier == accessibilityHit.processIdentifier
        }
        let accessibilityCandidate = accessibilityHit.window
            .flatMap { accessibilityBounds(of: $0) }
            .flatMap { WindowCandidateResolver.candidate(matchingAccessibilityBounds: $0, at: point, among: processCandidates) }
        guard let candidate = accessibilityCandidate ?? WindowCandidateResolver.topmostCandidate(
            at: point,
            candidates: processCandidates,
            excludingProcessID: excludingProcessID
        ) else { return nil }

        return accessibilityValidated(
            candidate,
            hitWindow: accessibilityHit.window,
            processIdentifier: accessibilityHit.processIdentifier,
            at: point,
            candidates: processCandidates
        )
            ? candidate
            : nil
    }

    func isCurrent(_ candidate: WindowCandidate) -> Bool {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionAll, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return false }
        let current = rows.compactMap(makeCandidate(from:))
        return WindowCandidateResolver.isCurrent(candidate, among: current)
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

    private func accessibilityIdentity(
        _ element: AXUIElement,
        processIdentifier: Int32,
        among candidates: [WindowCandidate]
    ) -> WindowCandidate? {
        guard let bounds = accessibilityBounds(of: element),
              let title = accessibilityTitle(of: element)
        else { return nil }
        for screen in NSScreen.screens {
            guard let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            let geometry = DisplayGeometry(
                identifier: displayID,
                frame: screen.frame,
                visibleFrame: screen.visibleFrame,
                coreGraphicsBounds: CGDisplayBounds(displayID)
            )
            if let match = WindowCandidateResolver.uniqueCandidate(
                processIdentifier: processIdentifier,
                bounds: geometry.coreGraphicsRect(fromAppKit: bounds),
                title: title,
                among: candidates
            ) {
                return match
            }
        }
        return nil
    }

    private func candidates(forAccessibilityBounds bounds: CGRect, title: String?, processIdentifier: Int32) -> WindowCandidate? {
        guard let rows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return nil }
        let current = rows.compactMap(makeCandidate(from:)).filter { $0.processIdentifier == processIdentifier }
        for screen in NSScreen.screens {
            guard let identifier = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { continue }
            let geometry = DisplayGeometry(identifier: identifier, frame: screen.frame, visibleFrame: screen.visibleFrame, coreGraphicsBounds: CGDisplayBounds(identifier))
            if let candidate = WindowCandidateResolver.uniqueCandidate(
                processIdentifier: processIdentifier,
                bounds: geometry.coreGraphicsRect(fromAppKit: bounds),
                title: title,
                among: current
            ) {
                return candidate
            }
        }
        return nil
    }

    private func accessibilityValidated(
        _ candidate: WindowCandidate,
        hitWindow: AXUIElement?,
        processIdentifier: Int32,
        at point: CGPoint,
        candidates: [WindowCandidate]
    ) -> Bool {
        guard let hitWindow else {
            return WindowCandidateResolver.singleWindowAtPointMatches(
                candidate,
                processIdentifier: processIdentifier,
                point: point,
                among: candidates
            )
        }
        var positionReference: CFTypeRef?
        var sizeReference: CFTypeRef?
        var titleReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(hitWindow, kAXPositionAttribute as CFString, &positionReference) == .success,
              AXUIElementCopyAttributeValue(hitWindow, kAXSizeAttribute as CFString, &sizeReference) == .success,
              let positionReference,
              let sizeReference
        else { return false }
        _ = AXUIElementCopyAttributeValue(hitWindow, kAXTitleAttribute as CFString, &titleReference)
        guard let positionValue = accessibilityValue(from: positionReference),
              let sizeValue = accessibilityValue(from: sizeReference)
        else { return false }

        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue, .cgPoint, &position),
              AXValueGetValue(sizeValue, .cgSize, &size)
        else { return false }

        let accessibilityBounds = CGRect(origin: position, size: size)
        let accessibilityTitle = titleReference as? String
        return WindowCandidateResolver.accessibilityHitMatches(
            candidate,
            processIdentifier: processIdentifier,
            point: point,
            accessibilityBounds: accessibilityBounds,
            title: accessibilityTitle,
            among: candidates
        )
    }

    private func accessibilityHit(at point: CGPoint) -> (window: AXUIElement?, processIdentifier: Int32)? {
        let system = AXUIElementCreateSystemWide()
        var hitElement: AXUIElement?
        guard AXUIElementCopyElementAtPosition(
            system,
            Float(point.x),
            Float(point.y),
            &hitElement
        ) == .success,
        let hitElement
        else { return nil }

        var processID: pid_t = 0
        guard AXUIElementGetPid(hitElement, &processID) == .success,
              processID > 0
        else { return nil }
        let window = containingWindow(for: hitElement, expectedProcessID: Int32(processID))
        return (window, Int32(processID))
    }

    private func containingWindow(for hitElement: AXUIElement, expectedProcessID: Int32) -> AXUIElement? {
        var currentElement = hitElement
        for _ in 0..<16 {
            var processID: pid_t = 0
            guard AXUIElementGetPid(currentElement, &processID) == .success,
                  processID == pid_t(expectedProcessID)
            else { return nil }

            var windowReference: CFTypeRef?
            if AXUIElementCopyAttributeValue(
                currentElement,
                kAXWindowAttribute as CFString,
                &windowReference
            ) == .success,
            let windowReference,
            let window = accessibilityElement(from: windowReference) {
                var windowProcessID: pid_t = 0
                if AXUIElementGetPid(window, &windowProcessID) == .success,
                   windowProcessID == pid_t(expectedProcessID) {
                    return window
                }
            }

            var roleReference: CFTypeRef?
            if AXUIElementCopyAttributeValue(
                currentElement,
                kAXRoleAttribute as CFString,
                &roleReference
            ) == .success,
            let role = roleReference as? String,
            role == (kAXWindowRole as String) {
                return currentElement
            }

            var parentReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                currentElement,
                kAXParentAttribute as CFString,
                &parentReference
            ) == .success,
            let parentReference,
            let parent = accessibilityElement(from: parentReference)
            else { return nil }
            currentElement = parent
        }
        return nil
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
