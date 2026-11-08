import SwiftUI

@main
struct DockMiniApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var environment: AppEnvironment

    init() {
        let environment = AppEnvironment()
        _environment = StateObject(wrappedValue: environment)
        appDelegate.bind(environment: environment)
    }

    var body: some Scene {
        MenuBarExtra(isInserted: .constant(false)) {
            EmptyView()
        } label: {
            EmptyView()
        }
    }
}
