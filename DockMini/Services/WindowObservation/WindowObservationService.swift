import AppKit

@MainActor
final class WindowObservationService: WindowObserving {
    private var workspaceTokens: [NSObjectProtocol] = []
    private var generation: UInt64 = 0

    func start(onChange: @escaping (WindowLifecycleEvent) -> Void) {
        guard workspaceTokens.isEmpty else { return }
        generation &+= 1
        let currentGeneration = generation
        let center = NSWorkspace.shared.notificationCenter
        let processNames: Set<Notification.Name> = [
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didLaunchApplicationNotification
        ]
        let names = processNames.union([
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ])
        workspaceTokens = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == currentGeneration else { return }
                    if name == NSWorkspace.didTerminateApplicationNotification,
                       let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                        onChange(.processTerminated(
                            processIdentifier: Int32(application.processIdentifier),
                            bundleIdentifier: application.bundleIdentifier
                        ))
                    } else {
                        let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                        onChange(.workspaceChanged(
                            processIdentifier: application.map { Int32($0.processIdentifier) },
                            bundleIdentifier: application?.bundleIdentifier
                        ))
                    }
                }
            }
        }
    }

    func stop() {
        generation &+= 1
        let center = NSWorkspace.shared.notificationCenter
        workspaceTokens.forEach(center.removeObserver)
        workspaceTokens.removeAll()
    }

    deinit {
        // Backstop in case the owner released the service without stop(). Notification-center
        // removal is thread-safe, so this is safe from the non-isolated deinit.
        let center = NSWorkspace.shared.notificationCenter
        workspaceTokens.forEach(center.removeObserver)
    }
}
