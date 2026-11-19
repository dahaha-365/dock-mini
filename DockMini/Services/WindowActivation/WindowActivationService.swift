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

        // The full session list is used, not only the visible one: a window can exist while it is
        // not on screen, for example when it is an inactive tab of a tabbed application.
        let candidates = try await windowDiscovery.allSessionWindowCandidates()
        guard let target = WindowCandidateResolver.currentCandidate(for: window, among: candidates) else {
            throw WindowServiceError.windowNoLongerAvailable
        }

        let applicationElement = AXApplicationCache.shared.application(for: pid)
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
            // The window is still in the session, but the application does not expose it as an
            // addressable Accessibility window right now. An inactive tab of a tabbed application
            // cannot be raised from the outside, so the application is brought to the front
            // instead and the caller reports the limitation.
            app.activate(options: [.activateIgnoringOtherApps])
            throw WindowServiceError.windowNotActivatable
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
    /// The window still exists, but the application cannot address it right now, for example an
    /// inactive tab of a tabbed application.
    case windowNotActivatable
    /// The window still exists but is not on screen, so it cannot be streamed live.
    case windowNotVisible

    /// Whether a failed activation means the pinned window itself is gone.
    ///
    /// A window that exists but cannot be raised right now stays available: it is still pinned and
    /// it becomes reachable again as soon as the application brings it forward.
    var marksPinnedWindowUnavailable: Bool {
        switch self {
        case .windowNotActivatable, .unsupportedWindow, .windowNotVisible:
            return false
        case .missingRuntimeIdentity, .processNotRunning, .accessibilityDenied,
             .accessibilityElementUnavailable, .windowNoLongerAvailable:
            return true
        }
    }
}
