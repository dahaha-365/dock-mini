# Permissions and Privacy

Dock Mini's Settings language selector changes app-owned interface text. macOS-owned permission dialogs and System Settings panes remain in the system's language.

The Settings footer is native SwiftUI, displaying the app icon, copyright year and bundle version. It adds no permission and accesses no window content or network resources.

Dock Mini may require:

The configurable global pin shortcut uses Carbon's `RegisterEventHotKey` application hotkey facility. It does not install a global keyboard event tap or request Input Monitoring permission on its own. Pinning the active foreign window still requires the existing Accessibility authorization. Dock Mini requests exclusive hotkey registration so macOS reports collisions with another exclusively registered application; Settings shows a warning emoji when the API reports a collision and allows the user to record a different combination or disable the shortcut. Carbon provides no public API for enumerating all application and system shortcuts, so Dock Mini cannot warn about every reserved or non-exclusive binding in advance.

## Accessibility

Used by P2 to validate the foreign window under the drag origin against the owning PID, window bounds and optional title, and to match/raise a pinned window on click. Dock Mini checks this permission at launch but requests it only after the user selects Request in Settings. Explain the use in the app before requesting access. Check `AXIsProcessTrusted()` and treat `kAXErrorAPIDisabled`, unsupported attributes/actions, protected apps and other AX errors as a rejected candidate or unavailable window with a recoverable status.

Settings displays the current Accessibility preflight result and offers separate bordered Request and Open Settings buttons. Request uses `AXIsProcessTrustedWithOptions` with the system prompt enabled. macOS controls whether and when it presents the prompt and may not repeat it after a prior decision; use Open Settings to grant or change access.

## Input Monitoring / event monitoring

P1 edge reveal uses an AppKit tracking area inside Dock Mini's own panel and does not install a global event tap. At launch, Dock Mini checks `CGPreflightListenEventAccess()` and starts P2 monitoring only if already authorized; it does not request Input Monitoring at launch. The Settings Request button activates Dock Mini and invokes `CGRequestListenEventAccess()`. Both APIs are available from macOS 10.15, within our macOS 13 minimum. Apple's SDK describes the request as potentially prompting, so macOS controls whether a dialog appears; a prior decision, app code identity, or OS policy may prevent another prompt. Request actions do not automatically open Settings; use the separate Open Settings button if macOS does not grant access. Input Monitoring and Accessibility are separate macOS privacy controls and cannot be combined into one OS dialog. Missing access keeps pinning off and shows a recoverable state; Input Monitoring preflight cannot distinguish pending approval from denial or prove list membership. After requests and when Settings regains focus, Dock Mini polls public preflight APIs without prompting, updates each status, and restarts pin monitoring if Input Monitoring and Accessibility have become authorized. Event-tap callbacks enqueue events and return immediately; window discovery runs after callback delivery. If macOS disables the tap, reset the in-progress drag, show status, and allow the user to retry. Do not attempt to bypass TCC.

Settings shows the current Input Monitoring process preflight result. “Process authorized” means only that `CGPreflightListenEventAccess()` returned true for the running process; it does not assert that Dock Mini appears in the System Settings list. There is no public macOS API to query that list. The bordered Request button calls `CGRequestListenEventAccess()` directly and reports the resulting preflight status; it neither guarantees a prompt nor automatic list registration. Keep Open Settings available even after process preflight succeeds so the user can inspect or add the app. Settings displays `Bundle.main.bundleURL` to identify the exact running app. If Dock Mini is absent, use the pane's add (`+`) control to select the packaged `.app`, not the inner executable or SwiftPM process from `swift run`; after enabling it, bounded status polling and foreground/focus refresh retry monitoring. Returning from System Settings should update status and retry without requiring a relaunch when macOS exposes the grant. If preflight remains stale or the event tap cannot start, quit and relaunch Dock Mini as a recovery step. macOS caches Input Monitoring and Screen Recording preflight results per process, so Refresh Status and Check Permission & Retry cannot observe a grant made after launch; Settings therefore offers Restart Dock Mini whenever a permission is missing. The restart uses a short-lived `/bin/sh` helper that waits for the current process to exit and then reopens the packaged bundle, because the single-instance lock would make an immediate second launch exit. Dock Mini cannot grant Input Monitoring itself or bypass TCC. An unauthorized status does not distinguish a first-time decision from denial or authorization granted to a different app code identity.

Privacy recovery tries the current `x-apple.systempreferences` Privacy & Security extension URL through Launch Services and falls back to the prior security-pane URL on macOS 13/14, then to the System Settings root if a pane deep link is rejected. Each step uses `NSWorkspace.open(_:configuration:completionHandler:)`; Dock Mini does not separately launch the System Settings bundle or use shell commands/private APIs. Failures are logged. The SwiftUI `MenuBarExtra` scene is retained only as an uninserted scene because Dock Mini owns its native status item and Settings window; the scene must not create a placeholder menu-bar icon or window at launch.

Privacy permissions are tied to an app's code identity and, depending on the permission, its bundle/path identity. `scripts/package-app.sh` signs the bundle using the `CFBundleIdentifier` from its Info.plist. It selects the valid `Dock Mini Local Signing` identity automatically when present; `CODE_SIGN_IDENTITY` overrides automatic selection. If no matching local identity exists, it falls back to ad-hoc signing, whose changing executable hash may cause macOS to treat rebuilt copies as different apps. Removing an old entry is only needed when stale identities have accumulated; it is not the way to make future grants persistent.

For repeatable development, keep using the same valid signing identity, bundle identifier `com.dockmini.app`, and packaged app path, and launch `dist/Dock Mini.app` rather than the SwiftPM executable. Check identities with `security find-identity -v -p codesigning`; pass an exact identity name through `CODE_SIGN_IDENTITY` to override automatic selection. Do not change the signing identity or bundle identifier after granting access unless you are prepared to authorize that new identity. Never copy or migrate TCC database entries manually.

## Screen & System Audio Recording / Screen Recording

ScreenCaptureKit may require Screen Recording permission to capture another app's window. Pin-time snapshot mode is the default and takes one still after a window is pinned; live mode starts capture only while a pinned item is hovered. Do not treat successful shareable-content enumeration as proof that capture permission is granted. Capture failures can also mean that the window closed, is protected, or is unsupported, so show a generic unavailable state and offer Screen Recording settings without asserting that permission was denied. Frame pixels and pin-time stills remain transient in memory; the still-image cache is capped at 32 MiB and evicted images are recaptured on demand. Stills are discarded on removal, preview-mode changes or app termination.

Settings reports `CGPreflightScreenCaptureAccess()` and offers separate bordered Request and Open Settings buttons; Request calls `CGRequestScreenCaptureAccess()`. These public APIs are available from macOS 10.15. A denied Screen Recording request is not necessarily shown again by macOS; the user may need to enable Dock Mini in System Settings. The preflight result reports process authorization only and does not guarantee capture of a particular protected or unsupported window.

## Data handling

- Saved entries are disabled by default. When enabled, the local versioned store contains only an item UUID, bundle identifier, display label and creation date; it excludes window titles, bounds, PID, CGWindowID, AX objects and screenshots.
- On relaunch, saved entries are unresolved. The user must choose the exact current window; same-title matching is never automatic. Legacy saved records migrate only safe fields and legacy titles are discarded.
- Disabling saved entries clears the saved store. “Clear Saved Windows” requires confirmation and clears both current dock items and saved entries.
- Diagnostics are copied only after explicit confirmation and contain OS/app versions and bounded state counts, not bundle identifiers, titles or content.
- Window pixels are transient and used only for the visible preview.
- Pin-time snapshots use `SCScreenshotManager.captureImage(contentFilter:configuration:completionHandler:)`, available from macOS 14.0 (current SDK declaration); the feature is unavailable on macOS 13 and reports a generic preview failure. No screenshot file is created.
- Do not upload, analyze remotely, or persist captured window contents.
- Do not log window contents or sensitive titles.
- Provide a clear way to remove pinned items and clear local data.

## Failure behavior

Permission denial must not crash the app. Explain which feature is unavailable and provide a direct route to the relevant macOS Settings pane where supported.

## P2 opt-in verification

Cross-process pinning and permission recovery are manual tests on physical Apple Silicon macOS. Follow `docs/manual-tests/p2-window-pinning.md`; CI must not request either permission.

## P3 opt-in verification

Cross-process window capture, first-use Screen Recording authorization, protected-window behavior, and stopping on exit/quit require physical Apple Silicon verification. Follow `docs/manual-tests/p3-window-preview.md`; CI must not request permission or persist captured content.

## P4 opt-in verification

Drag monitoring starts automatically when permissions are already authorized or after the first system request succeeds. P4 does not broaden permissions or intercept system gestures: the session event tap is listen-only. Verify permission revocation and display/Space lifecycle using `docs/manual-tests/p4-window-reliability.md`.

## P5 opt-in verification

Saved entries introduce no additional macOS permission. Verify opt-in defaults, restart and explicit reattachment, migration, clear/disable semantics, and consent-gated diagnostics using `docs/manual-tests/p5-saved-windows.md`. Cross-process window resolution still requires physical Apple Silicon macOS; automated tests must not depend on TCC permissions.

## P6 opt-in verification

Pin-time snapshots use the existing user-authorized ScreenCaptureKit boundary and add no permission bypass or persistent screenshot storage. Restoring original window position uses the existing Accessibility grant and may be refused by target applications. Verify the UI and API failure behavior using `docs/manual-tests/p6-panel-window-actions.md`.
