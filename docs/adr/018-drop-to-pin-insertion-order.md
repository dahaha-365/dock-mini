# ADR-018: Place newly pinned windows at the drop position

- Status: Accepted
- Date: 2026-11-09

## Context

External window drops currently pin successfully but always append to the end of the Dock Mini list. This prevents users from choosing a window's position as they pin it and makes the insertion location ambiguous when the list is long.

## Decision

Pass the validated mouse-up point from the existing listen-only drag monitor into the pin action. Convert the point from Core Graphics display coordinates into the Dock panel's local coordinate space and determine an insertion index from the centers of the currently rendered items along the active list axis. Insert at that index before updating the existing in-memory and opt-in persisted order. If layout geometry is not yet available, preserve append behavior. The empty-list insertion index is zero.

## Alternatives

- Always append: rejected because users cannot select a position while pinning.
- Add a second SwiftUI drop target: rejected because Dock Mini already uses a validated global event-tap path and a second path risks inconsistent identity checks and permission behavior.
- Reorder after pinning only: rejected because it adds an unnecessary second gesture.

## Consequences

The existing exact-window validation and runtime-identity rules remain unchanged. Insertion follows the horizontal axis for a bottom dock and the vertical axis for left/right docks. Multi-display coordinate conversion uses the existing `DisplayGeometry` service. Manual cross-process drag verification is still required on physical macOS.
