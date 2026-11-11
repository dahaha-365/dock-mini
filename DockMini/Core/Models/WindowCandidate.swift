import Foundation

struct WindowCandidate: Hashable, Sendable {
    let windowID: UInt32
    let processIdentifier: Int32
    let bundleIdentifier: String
    let title: String?
    let ownerName: String?
    let bounds: CGRect
    var isOnScreen: Bool = true

    func matchesRuntimeIdentity(of other: WindowCandidate) -> Bool {
        windowID == other.windowID &&
            processIdentifier == other.processIdentifier &&
            bundleIdentifier == other.bundleIdentifier
    }
}
