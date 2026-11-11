import Foundation

enum LaunchAtLoginState: Equatable, Sendable {
    case disabled
    case enabled
    case requiresApproval
    case notFound

    var isOn: Bool {
        self == .enabled || self == .requiresApproval
    }
}
