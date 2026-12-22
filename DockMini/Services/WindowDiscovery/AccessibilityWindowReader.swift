import ApplicationServices
import CoreGraphics

/// Reads the windows an application reports through Accessibility, to tell a Stage Manager
/// presentation apart from the window itself.
@MainActor
protocol AccessibilityWindowReading {
    /// The Accessibility standard windows of the application: their titles and real frames. Runs off
    /// the main actor because it messages the application.
    func standardWindows(ofProcessIdentifier processIdentifier: Int32) async -> [AccessibilityWindowFrame]
}

@MainActor
final class AccessibilityWindowReader: AccessibilityWindowReading {
    private let axApplicationCache: AXApplicationCache

    init(axApplicationCache: AXApplicationCache = .shared) {
        self.axApplicationCache = axApplicationCache
    }

    func standardWindows(ofProcessIdentifier processIdentifier: Int32) async -> [AccessibilityWindowFrame] {
        let cache = axApplicationCache
        return await Task.detached(priority: .userInitiated) {
            Self.readStandardWindows(processIdentifier: processIdentifier, using: cache)
        }.value
    }

    /// Accessibility and the window list can disagree about a window's frame; the real frame is what
    /// separates a Stage Manager thumbnail from its window. Shared with the off-main window snapshot,
    /// which reads the same standard windows to build reattachment choices.
    nonisolated static func readStandardWindows(
        processIdentifier: Int32,
        using cache: AXApplicationCache
    ) -> [AccessibilityWindowFrame] {
        guard AXIsProcessTrusted() else { return [] }
        var windowsReference: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            cache.application(for: processIdentifier),
            kAXWindowsAttribute as CFString,
            &windowsReference
        ) == .success,
        let windows = windowsReference as? [AXUIElement]
        else { return [] }
        return windows.compactMap { window in
            var subroleReference: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                window,
                kAXSubroleAttribute as CFString,
                &subroleReference
            ) == .success,
            (subroleReference as? String) == (kAXStandardWindowSubrole as String)
            else { return nil }
            var titleReference: CFTypeRef?
            AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleReference)
            guard let frame = bounds(of: window) else { return nil }
            return AccessibilityWindowFrame(title: titleReference as? String, frame: frame)
        }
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
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(unsafeBitCast(positionReference, to: AXValue.self), .cgPoint, &position),
              AXValueGetValue(unsafeBitCast(sizeReference, to: AXValue.self), .cgSize, &size)
        else { return nil }
        return CGRect(origin: position, size: size)
    }
}
