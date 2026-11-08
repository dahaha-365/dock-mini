# ADR-015: Keep app launch menu-bar-only and launch privacy settings explicitly

- Status: Accepted
- Date: 2026-11-08

## Context

The application owns its status item and Settings window through AppKit. A SwiftUI Settings scene can instantiate a blank default Settings window at launch, while a SwiftUI `MenuBarExtra` can create a duplicate item. Privacy links using the former System Preferences pane identifier can fail on current macOS releases.

## Decision

Keep the SwiftUI scene required by the `App` entry point as a macOS 13 `MenuBarExtra` with `isInserted` bound to a constant `false`; AppKit remains the sole owner of the visible status item and Settings window. Initialize the app through `NSApplicationDelegate` instead of depending on a SwiftUI scene's `onAppear`. Start the Dock Mini services only once. For privacy recovery, pass the `x-apple.systempreferences` Privacy & Security extension URL directly to `NSWorkspace.open(_:)`; Launch Services is responsible for launching or activating System Settings. Do not separately launch the app bundle first, because that can request a duplicate launch and display a system failure alert. Log URL-open failures. Do not use private APIs or attempt to change TCC state.

## Alternatives

- Keep an empty SwiftUI `Settings` scene: rejected because it can present a blank Settings window during startup.
- Keep an inserted SwiftUI `MenuBarExtra`: rejected because Dock Mini already owns a native `NSStatusItem`.
- Open a legacy `com.apple.preference.security` pane URL: rejected because it targets the old System Preferences navigation and fails on current systems.
- Explicitly launch System Settings before opening the pane URL: rejected because it can duplicate URL-handler activation and trigger a system launch error.
- Launch System Settings through shell commands or private APIs: rejected in favor of public `NSWorkspace` URL handling.

## Consequences

Launch remains a menu-bar-only app with no unwanted SwiftUI window or duplicate status item. Privacy routes ask Launch Services to open the current settings URL; macOS may change supported pane URL parameters across releases, and the app cannot guarantee that every pane will appear. Verify all three routes on physical macOS. Logging records whether the URL-open request was accepted.
