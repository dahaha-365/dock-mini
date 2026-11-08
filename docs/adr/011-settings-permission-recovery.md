# ADR-011: Show permission status with direct recovery actions

- Status: Accepted
- Date: 2026-11-06

## Context

Permission requests are independent, and macOS may not repeat a request after denial. A Settings page that only shows a generic pinning failure does not tell users which capability is missing or how to recover. Screen Recording authorization is also process-level and cannot guarantee capture of every window.

## Decision

Show preflight authorization status for Input Monitoring, Accessibility and Screen Recording in Settings. Label Input Monitoring specifically as process-authorized, because Core Graphics preflight only describes the current process and macOS provides no public API to verify whether a named app appears in the Input Monitoring list. Keep its Open Settings control available even after preflight succeeds, and show the running app bundle path so users can add that exact packaged app with the system UI. Provide separate native bordered Request and Open Settings buttons as applicable. Request calls the corresponding public authorization API once per click; it does not promise a new system dialog or list registration. Poll preflight briefly after an Input Monitoring request, then open System Settings if it remains unavailable. Refresh statuses and retry pin monitoring when Settings regains focus, and refresh permissions when the app returns to the foreground; a user may still need to quit and relaunch after changing Input Monitoring. Do not bypass TCC or treat an authorized Screen Recording preflight as proof that a specific window is capturable.

## Alternatives

- Use a single combined permission request: rejected because macOS manages the permissions independently.
- Hide the Settings route when requesting: rejected because macOS may not present the request again after denial.
- Infer Screen Recording authorization from window enumeration or capture success alone: rejected because capture can fail for window-specific reasons.

## Consequences

Users can identify missing authorization and either request access or open its System Settings pane. A Request click may not produce a dialog after macOS has already presented or recorded a decision; the Settings route remains available. Status cannot distinguish undecided access from denial, may not reflect a grant until the app becomes active again or restarts, and does not guarantee that a protected or unsupported window can be captured. Permission UI and actual TCC behavior require manual verification on macOS.
