import SwiftUI

@main
struct DockMiniApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var environment = AppEnvironment()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
                .environmentObject(environment)
        } label: {
            Label("Dock Mini", systemImage: "macwindow")
                .onAppear {
                    appDelegate.startDockMini(using: environment)
                }
        }
        .menuBarExtraStyle(.menu)
        .environment(\.locale, Locale(identifier: environment.configuration.language.rawValue))
    }
}
