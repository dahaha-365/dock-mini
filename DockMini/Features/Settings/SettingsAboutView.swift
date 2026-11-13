import AppKit
import SwiftUI

struct SettingsAboutView: View {
    @EnvironmentObject private var environment: AppEnvironment

    private var appVersion: String {
        guard let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
              !version.isEmpty
        else { return "Development" }
        return version
    }

    var body: some View {
        VStack(spacing: 2) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 40, height: 40)
                .accessibilityLabel("Dock Mini")

            let year = String(Calendar.current.component(.year, from: Date()))
            Text("© \(year) Dock Mini")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(DockStrings.text(.version, language: environment.configuration.language)) \(appVersion)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}
