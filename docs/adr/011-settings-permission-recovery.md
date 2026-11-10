# ADR-011: Show permission status with direct recovery actions

- Status: Accepted
- Date: 2026-11-06

## Context

Permission requests are independent, and macOS may not repeat a request after denial. A Settings page that only shows a generic pinning failure does not tell users which capability is missing or how to recover. Screen Recording authorization is also process-level and cannot guarantee capture of every window.

## Decision

Show preflight authorization status for Input Monitoring, Accessibility and Screen Recording in Settings. Use non-prompting checks for display/refresh, and keep each explicit Request action separate from Open Settings. Request calls only the relevant public macOS API, then performs bounded polling through non-prompting preflight checks; it never automatically opens Settings or issues repeated requests. Label Input Monitoring specifically as process-authorized, because Core Graphics preflight describes only the current process and macOS provides no public API to verify whether a named app appears in the Input Monitoring list. Keep its Open Settings control available even after preflight succeeds, and show the running app bundle path so users can add that exact packaged app with the system UI. Route privacy panes using the current Privacy & Security extension URL and a fallback sequence for older macOS or failed deep links, ending at the System Settings root. Refresh statuses when Settings regains focus, after returning from System Settings, and when the app returns to the foreground. When a privacy pane is opened from Settings, poll the public `NSWorkspace.frontmostApplication` state until System Settings yields frontmost status back to Dock Mini, then explicitly activate and order the visible Settings window as key/front. Keep this bounded to the active recovery session and stop when Settings closes. Both the Settings refresh button and menu-bar retry command explicitly re-read all permission preflight results before retrying pin monitoring. Indicate incomplete authorization in the menu-bar retry item. Do not bypass TCC or treat an authorized Screen Recording preflight as proof that a specific window is capturable. Polling can detect a grant during the active session, but cannot force macOS to grant Input Monitoring without the user authorizing the app identity.

## Alternatives

- Use a single combined permission request: rejected because macOS manages the permissions independently.
- Hide the Settings route when requesting: rejected because macOS may not present the request again after denial.
- Infer Screen Recording authorization from window enumeration or capture success alone: rejected because capture can fail for window-specific reasons.

## Consequences

Users can identify missing authorization and either request access or open its System Settings pane. A Request click may not produce a dialog after macOS has already presented or recorded a decision; the Settings route remains available. Status cannot distinguish undecided access from denial and does not guarantee that a protected or unsupported window can be captured. Input Monitoring preflight may remain stale until macOS refreshes its TCC result; relaunch remains a documented recovery step, not an authorization bypass. Permission UI and actual TCC behavior require manual verification on macOS.
