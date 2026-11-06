# ADR-013: Keep Dock revealed while preview is hovered

- Status: Accepted
- Date: 2026-11-06

## Context

The Dock panel and its window preview are separate non-activating panels. Previously, Dock auto-hide tracked only pointer entry/exit over the Dock; moving to the preview caused the Dock's hide timer to start even though the user was still interacting with the preview.

## Decision

Track pointer occupancy of the Dock and preview as independent inputs to the reveal state machine. Entering the preview cancels any pending Dock hide. Exiting the Dock schedules a hide only if the pointer is not already over the preview. Exiting the preview schedules a hide only if the pointer is also outside the Dock. Keep preview stream stop grace-period handling separate from Dock auto-hide scheduling.

## Alternatives

- Extend the hide delay: rejected because it only masks timing-dependent failures and does not model pointer ownership.
- Keep the Dock revealed whenever any preview exists: rejected because it would leave the Dock visible after the pointer leaves both panels.

## Consequences

The state machine remains deterministic and unit-testable. Physical macOS verification is required for pointer transitions between separate panels, including all Dock edges and short auto-hide delays.
