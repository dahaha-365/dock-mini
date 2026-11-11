import Foundation

enum PrivacySettingsPane: String, CaseIterable {
    case accessibility
    case inputMonitoring
    case screenRecording

    var identifier: String {
        switch self {
        case .accessibility: "Privacy_Accessibility"
        case .inputMonitoring: "Privacy_ListenEvent"
        case .screenRecording: "Privacy_ScreenCapture"
        }
    }

    var labelKey: DockStrings.Key {
        switch self {
        case .accessibility: .accessibility
        case .inputMonitoring: .inputMonitoring
        case .screenRecording: .screenRecording
        }
    }
}

enum PrivacySettingsURLBuilder {
    static func urls(for pane: PrivacySettingsPane, macOSMajorVersion: Int) -> [URL] {
        let modernURL = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(pane.identifier)")
        let legacyURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane.identifier)")
        let generalURL = URL(string: "x-apple.systempreferences:")
        let paneURLs = macOSMajorVersion < 15 ? [legacyURL, modernURL] : [modernURL, legacyURL]
        return (paneURLs + [generalURL]).compactMap { $0 }
    }
}
