import Foundation

enum DockPanelMoveThreshold {
    static let activationDelay: TimeInterval = 0.15

    static func hasElapsed(since mouseDownTime: TimeInterval, at eventTime: TimeInterval) -> Bool {
        eventTime - mouseDownTime >= activationDelay
    }
}
