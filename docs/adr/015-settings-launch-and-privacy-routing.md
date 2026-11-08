# ADR-015: Keep app launch menu-bar-only and launch privacy settings explicitly

- Status: Accepted
- Date: 2026-11-08

## Context

The application owns its status item and Settings window through AppKit. A SwiftUI Settings scene can instantiate a blank default Settings window at launch, while a SwiftUI `MenuBarExtra` can create a duplicate item. Privacy links using the former System Preferences pane identifier can fail on current macOS releases.

## Decision

Keep the SwiftUI scene required by the `App` entry point as a macOS 13 `MenuBarExtra` with `isInserted` bound to a constant `false`; AppKit remains the sole owner of the visible status item and Settings window. Initialize the app through `NSApplicationDelegate` instead of depending on a SwiftUI scene's `onAppear`. Start the Dock Mini services only once. For privacy recovery, open the current `x-apple.systempreferences` Privacy & Security extension URL through the public asynchronous `NSWorkspace.open(_:configuration:completionHandler:)` API. On supported older systems or after a URL failure, try the legacy security pane and finally the System Settings root. Launch Services activates System Settings; do not separately launch the app bundle first. Log failures, use only non-prompting preflight APIs for status refresh, and keep permission prompts behind explicit user actions. Do not use private APIs or attempt to change TCC state.

## Alternatives

- Keep an empty SwiftUI `Settings` scene: rejected because it can present a blank Settings window during startup.
- Keep an inserted SwiftUI `MenuBarExtra`: rejected because Dock Mini already owns a native `NSStatusItem`.
- Open a legacy `com.apple.preference.security` pane URL: rejected because it targets the old System Preferences navigation and fails on current systems.
- Explicitly launch System Settings before opening the pane URL: rejected because it can duplicate URL-handler activation and trigger a system launch error.
- Launch System Settings through shell commands or private APIs: rejected in favor of public `NSWorkspace` URL handling.
- Depend on one pane identifier across all macOS versions: rejected because supported Settings navigation identifiers differ and may stop resolving.

## Consequences

Launch remains a menu-bar-only app with no unwanted SwiftUI window or duplicate status item. Privacy routes try current and compatibility URLs before falling back to Settings root. macOS still controls whether permission prompts appear and may change URL routing; verify all three routes and each supported OS version on physical macOS. Logging records URL failures.
