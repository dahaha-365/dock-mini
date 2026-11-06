import SwiftUI

struct MenuBarContent: View {
    @EnvironmentObject private var environment: AppEnvironment

    private func t(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: environment.configuration.language)
    }

    var body: some View {
        Group {
            Button(t(.addActiveWindow)) {
                environment.addFrontmostWindow()
            }
            if environment.pinnedWindows.isEmpty {
                Text(t(.noPinnedWindows))
            } else {
                Section(t(.pinnedWindows)) {
                    ForEach(environment.pinnedWindows) { window in
                        HStack(spacing: 8) {
                            Button {
                                if window.availability == .needsReattachment {
                                    environment.beginReattachment(id: window.id)
                                } else {
                                    environment.activate(window)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    appIcon(for: window)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 16, height: 16)
                                    Text(window.title ?? window.displayLabel)
                                        .lineLimit(1)
                                }
                            }
                            Button {
                                environment.removePinnedWindow(id: window.id)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .controlSize(.small)
                            .accessibilityLabel(t(.removeFromDock))
                            .help(t(.removeFromDock))
                        }
                    }
                }
            }
            Divider()
            Button(t(.showDockPanel)) { environment.showDockPanel() }
            Button(t(.checkPermissionRetry)) {
                environment.refreshWindowPinningPermission()
            }
            Button(t(.settings)) { environment.showSettings() }
            Button(t(.quit)) { NSApp.terminate(nil) }
        }
    }

    private func appIcon(for window: PinnedWindow) -> Image {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: window.bundleIdentifier) else {
            return Image(systemName: window.availability == .available ? "app" : "exclamationmark.triangle")
        }
        return Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
    }
}
