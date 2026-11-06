import Foundation

struct WindowCaptureIdentity: Equatable {
    let windowID: UInt32
    let processIdentifier: Int32
}

enum WindowCaptureTargetResolver {
    static func uniqueIndex(
        for identity: WindowCaptureIdentity,
        among candidates: [WindowCaptureIdentity]
    ) -> Int? {
        let matches = candidates.indices.filter { candidates[$0] == identity }
        guard matches.count == 1 else { return nil }
        return matches[0]
    }
}
