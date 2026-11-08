# ADR-010: Startup pinning and panel presentation

- Status: Accepted
- Date: 2026-11-05

## Context

The panel could fail to reveal correctly at the left edge, preview metadata ignored the title visibility preference, and the preview panel's native shadow/material layers could create a dark perimeter. Pin monitoring should be ready at launch when permissions are already granted, without consuming or interrupting a first-time Input Monitoring permission request.

## Decision

Keep the hidden Dock panel at its full configured size, including the portion outside the display; never intersect its frame with the display rect. Use a panel-owned frame update method so programmatic positioning and animation do not trigger user drag-and-snap behavior. Show the app name in the preview header, conditionally show the window title using the existing preference, and clip the preview hosting/material layers to a continuous rounded shape with no native shadow.

At launch, preflight Input Monitoring and Accessibility and start pin monitoring only when both are already authorized. Request Input Monitoring only from the explicit Settings action. Activate the app before calling `CGRequestListenEventAccess()`; poll non-prompting status checks for a bounded interval after requests, but never open Settings automatically or repeat a request. Keep the separate immediate Open Settings action. macOS controls whether a permission dialog appears and may not repeat it after a prior decision; do not persist an app-side "requested once" flag that suppresses later explicit user requests.

## Alternatives

- Clip the hidden panel frame to the screen: rejected because it changes the window's layout size while hidden and can make reveal geometry/content inconsistent.
- Retain the preview panel shadow: rejected because it creates a dark halo around translucent rounded content.
- Request permissions during startup: rejected because it can consume a first-time request before the user understands the prompt and prevent an explicit Settings retry.
- Promise a single combined macOS permission dialog: rejected because macOS manages these capabilities independently.

## Consequences

The first launch performs preflight only; the user initiates Input Monitoring requests from Settings. Subsequent launches start already-authorized monitoring without reopening prompts. When a request cannot authorize access, the app offers the matching System Settings pane and the user can retry after granting permission. Panel reveal and preview appearance still need manual verification across actual displays, Spaces and macOS appearances.
