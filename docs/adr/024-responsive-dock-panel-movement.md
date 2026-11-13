# ADR-024: Avoid redraw requests during Dock panel movement

- Status: Accepted
- Date: 2026-11-13

## Context

The Dock panel's blank-area move handler updates its frame for every tracked drag event. The panel content and size do not change during movement, but each frame update requested that AppKit redraw the views, adding unnecessary work on the pointer-tracking path.

## Decision

Use `NSWindow.setFrame(_:display:)` with `display: false` for direct movement updates only. Continue using display-enabled updates for ordinary layout/frame changes and for the edge-snap animation after mouse-up. At the time of this decision, the 0.25-second long-press threshold was unchanged; ADR-025 later shortens it to 0.15 seconds. After activation, retain the closed-hand cursor throughout the drag and restore the cursor on release. Global pointer deltas and edge-snap/persistence behavior remain unchanged.

The method is in the selected macOS SDK's public AppKit `NSWindow` declaration without a later-version availability gate, so it is available at the app's macOS 13 deployment target. Apple's documentation states that the flag controls whether views needing display are redrawn. It does not promise that all WindowServer compositing or other system work is eliminated; verify smoothness on physical Apple Silicon macOS.

## Alternatives

- Redraw the panel for every movement update: unnecessary because the panel's content and dimensions remain unchanged.
- Replace the tracking loop with a global event tap: rejected because it adds permission and event-tap lifecycle requirements for movement inside Dock Mini's own panel.

## Consequences

Frame updates remain event-driven and the panel's backing content can be reused while moving. Layout changes, resize operations, and snap animations retain their existing display behavior. Physical drag smoothness and final snapping still require manual verification.
