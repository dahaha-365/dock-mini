import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class WindowActivationService: WindowActivating {
    private let windowDiscovery: WindowDiscovering

    init(windowDiscovery: WindowDiscovering) {
        self.windowDiscovery = windowDiscovery
    }

    func activate(_ window: PinnedWindow) async throws {
        guard let pid = window.processIdentifier else {
            throw WindowServiceError.missingRuntimeIdentity
        }
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            throw WindowServiceError.processNotRunning
        }
        guard AXIsProcessTrusted() else {
            throw WindowServiceError.accessibilityDenied
        }

        let candidates = try await windowDiscovery.visibleWindowCandidates()
        guard let target = WindowCandidateResolver.currentCandidate(for: window, among: candidates) else {
            throw WindowServiceError.windowNoLongerAvailable
        }

        let applicationElement = AXUIElementCreateApplication(pid_t(pid))
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            applicationElement,
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success,
        let windowsReference,
        let windows = windowsReference as? [AXUIElement]
        else {
            throw WindowServiceError.accessibilityElementUnavailable
        }

        let matchingWindows = windows.filter { element in
            guard let bounds = bounds(of: element) else { return false }
            var titleReference: CFTypeRef?
            let titleStatus = AXUIElementCopyAttributeValue(
                element,
                kAXTitleAttribute as CFString,
                &titleReference
            )
            let title = titleStatus == .success ? titleReference as? String : nil
            guard let candidate = WindowCandidateResolver.uniqueCandidate(
                processIdentifier: pid,
                bounds: bounds,
                title: title,
                among: candidates
            ) else { return false }
            return candidate.matchesRuntimeIdentity(of: target)
        }
        guard matchingWindows.count == 1, let targetWindow = matchingWindows.first else {
            throw WindowServiceError.accessibilityElementUnavailable
        }

        guard app.activate(options: [.activateIgnoringOtherApps]) else {
            throw WindowServiceError.processNotRunning
        }
        guard AXUIElementPerformAction(targetWindow, kAXRaiseAction as CFString) == .success else {
            throw WindowServiceError.unsupportedWindow
        }
    }

    private func bounds(of element: AXUIElement) -> CGRect? {
        var positionReference: CFTypeRef?
        var sizeReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXPositionAttribute as CFString,
            &positionReference
        ) == .success,
        AXUIElementCopyAttributeValue(
            element,
            kAXSizeAttribute as CFString,
            &sizeReference
        ) == .success,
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
}

enum WindowServiceError: Error {
    case missingRuntimeIdentity
    case processNotRunning
    case accessibilityDenied
    case accessibilityElementUnavailable
    case windowNoLongerAvailable
    case unsupportedWindow
}
