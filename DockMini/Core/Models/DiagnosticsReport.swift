import Foundation

struct DiagnosticsReport: Equatable {
    let operatingSystemVersion: String
    let applicationVersion: String
    let pinnedCount: Int
    let availableCount: Int
    let unavailableCount: Int
    let needsReattachmentCount: Int

    var text: String {
        [
            "Dock Mini diagnostics",
            "macOS: \(operatingSystemVersion)",
            "App: \(applicationVersion)",
            "Pinned items: \(pinnedCount)",
            "Available: \(availableCount)",
            "Unavailable: \(unavailableCount)",
            "Needs reattachment: \(needsReattachmentCount)"
        ].joined(separator: "\n")
    }

    static func make(windows: [PinnedWindow], operatingSystemVersion: String, applicationVersion: String) -> DiagnosticsReport {
        DiagnosticsReport(
            operatingSystemVersion: operatingSystemVersion,
            applicationVersion: applicationVersion,
            pinnedCount: windows.count,
            availableCount: windows.filter { $0.availability == .available }.count,
            unavailableCount: windows.filter { $0.availability == .ownerTerminated || $0.availability == .windowUnavailable }.count,
            needsReattachmentCount: windows.filter { $0.availability == .needsReattachment }.count
        )
    }
}
