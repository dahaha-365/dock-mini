# ADR-027: Preserve dock position across system display changes

- Status: Accepted
- Date: 2026-11-16

## Context

macOS may reposition a panel during display wake/reconnect or login. Treating every non-Dock-Mini frame change as a new user position and persisting it can make normalized edge placement creep over repeated cycles. Snapping also needs the actual panel length when pinned items have expanded it beyond the configured base length.

## Decision

Debounce system-driven `windowDidMove` notifications, choose the screen currently containing the panel, and restore the frame from the existing normalized edge configuration. Do not persist a frame that macOS moved. Only the explicit Dock Mini move gesture and resize path update the stored position. When that explicit move snaps, calculate the target panel length using the current pinned item count so normalization uses the rendered dimensions for left, right, and bottom docks.

## Alternatives

- Persist every settled `windowDidMove` frame: rejected because system repositioning during screen changes must not gradually rewrite user placement.
- Preserve pixel coordinates across all display changes: rejected because normalized placement is intended to adapt to displays with different usable dimensions.

## Consequences

System moves are restored to the saved relative position on the selected screen. Explicit user moves still snap and persist. Screen sleep/wake, login, display reconnection, all three edges, and auto-expanded panel lengths require physical-device verification.
