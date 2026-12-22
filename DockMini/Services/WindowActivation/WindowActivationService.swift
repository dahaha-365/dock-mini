import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class WindowActivationService: WindowActivating {
    private let windowDiscovery: WindowDiscovering
    private let axApplicationCache: AXApplicationCache

    init(windowDiscovery: WindowDiscovering, axApplicationCache: AXApplicationCache = .shared) {
        self.windowDiscovery = windowDiscovery
        self.axApplicationCache = axApplicationCache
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

        // The application comes to the front before the window is looked up: an application in the
        // background exposes only some of its windows through Accessibility, so the window of a
        // background application cannot be found there at all.
        if !app.isActive {
            app.unhide()
        }
        let activated = app.activate(options: [.activateIgnoringOtherApps])
        if let error = WindowActivationFrontPolicy.error(
            activateSucceeded: activated,
            isProcessAlive: windowDiscovery.isProcessRunning(pid)
        ) {
            throw error
        }

        // Resolving the Accessibility window and raising it both message the application, so they
        // run off the main actor: an application that is busy must not stall the UI while one of
        // its windows is activated.
        let cache = axApplicationCache
        let outcome = await Task.detached(priority: .userInitiated) {
            await Self.raise(target, among: candidates, using: cache)
        }.value
        switch outcome {
        case .raised:
            return
        case .notAddressable:
            // The window is still in the session, but the application does not expose it as an
            // addressable Accessibility window right now. An inactive tab of a tabbed application
            // cannot be raised from the outside.
            throw WindowServiceError.windowNotActivatable
        case .raiseFailed:
            throw WindowServiceError.unsupportedWindow
        }
    }

    private enum RaiseOutcome: Sendable {
        case raised
        case notAddressable
        case raiseFailed
    }

    /// Brings the window to the front of its application.
    ///
    /// The tree of the application settles a moment after it came to the front, so the lookup is
    /// repeated a few times before the window is treated as not addressable.
    private nonisolated static func raise(
        _ target: WindowCandidate,
        among candidates: [WindowCandidate],
        using cache: AXApplicationCache
    ) async -> RaiseOutcome {
        var window = addressableWindow(of: target, among: candidates, using: cache)
        if window == nil {
            for _ in 0..<3 {
                try? await Task.sleep(for: .milliseconds(120))
                window = addressableWindow(of: target, among: candidates, using: cache)
                if window != nil { break }
            }
        }
        guard let window else { return .notAddressable }
        return AXUIElementPerformAction(window, kAXRaiseAction as CFString) == .success
            ? .raised
            : .raiseFailed
    }

    /// The Accessibility window that belongs to the given session window.
    ///
    /// An application that exposes the same window twice is still one window: the standard window
    /// is the real one.
    private nonisolated static func addressableWindow(
        of target: WindowCandidate,
        among candidates: [WindowCandidate],
        using cache: AXApplicationCache
    ) -> AXUIElement? {
        let applicationElement = cache.application(for: target.processIdentifier)
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            applicationElement,
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success,
        let windowsReference,
        let windows = windowsReference as? [AXUIElement]
        else { return nil }

        var matches: [(element: AXUIElement, isStandardWindow: Bool)] = []
        for element in windows {
            guard let bounds = bounds(of: element) else { continue }
            let title = title(of: element)
            guard let candidate = WindowCandidateResolver.addressableCandidate(
                processIdentifier: target.processIdentifier,
                bounds: bounds,
                title: title,
                among: candidates
            ) else { continue }
            guard candidate.matchesRuntimeIdentity(of: target) else { continue }
            let subrole = copyAttribute(element, kAXSubroleAttribute as String) as? String
            matches.append((element, subrole == kAXStandardWindowSubrole))
        }
        if let standard = matches.first(where: { $0.isStandardWindow }) {
            return standard.element
        }
        return matches.first?.element
    }

    private nonisolated static func title(of element: AXUIElement) -> String? {
        var reference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXTitleAttribute as CFString,
            &reference
        ) == .success else { return nil }
        return reference as? String
    }

    private nonisolated static func copyAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var reference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &reference) == .success else { return nil }
        return reference
    }

    private nonisolated static func bounds(of element: AXUIElement) -> CGRect? {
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
