import Foundation

enum DragMonitorStatus: Equatable, Sendable {
    case stopped
    case listening
    case inputMonitoringRequired
    case accessibilityDenied
    case eventTapUnavailable
    case eventTapDisabled
    case windowNotPinned
    case windowNoLongerAvailable
    case windowAlreadyPinned
    case outsideDropTarget
    case previewUnavailable

    var message: String {
        switch self {
        case .stopped: "Window pinning is off"
        case .listening: "Ready to pin windows"
        case .inputMonitoringRequired: "Allow Dock Mini in Input Monitoring settings, then check permission and retry."
        case .accessibilityDenied: "Allow Dock Mini in Accessibility settings, then check permission and retry."
        case .eventTapUnavailable: "Mouse monitoring could not start"
        case .eventTapDisabled: "Mouse monitoring was disabled by macOS"
        case .windowNotPinned: "Window not pinned. Dock Mini couldn't match the dragged window to an app window. Try dragging its title bar."
        case .windowNoLongerAvailable: "The dragged window changed or closed before drop. Try again."
        case .windowAlreadyPinned: "This window is already pinned."
        case .outsideDropTarget: "Drop the window inside Dock Mini to pin it."
        case .previewUnavailable: "Preview unavailable. Check Screen Recording settings or try another window."
        }
    }

    func localizedMessage(language: DockLanguage) -> String {
        let key: DockStrings.Key
        switch self {
        case .stopped: key = .pinningOff
        case .listening: key = .readyToPin
        case .inputMonitoringRequired: key = .allowInputMonitoring
        case .accessibilityDenied: key = .allowAccessibility
        case .eventTapUnavailable: key = .mouseMonitoringUnavailable
        case .eventTapDisabled: key = .mouseMonitoringDisabled
        case .windowNotPinned: key = .windowNotPinned
        case .windowNoLongerAvailable: key = .windowNoLongerAvailable
        case .windowAlreadyPinned: key = .windowAlreadyPinned
        case .outsideDropTarget: key = .dropInsideDock
        case .previewUnavailable: key = .previewUnavailableStatus
        }
        return DockStrings.text(key, language: language)
    }
}
