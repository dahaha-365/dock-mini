# ADR-002: Panel-local tracking for edge reveal

- Status: Accepted
- Date: 2026-11-04

## Context

P1 needs pointer entry/exit to reveal and retract the Dock without implementing cross-app drag recognition. A global event tap would add privacy authorization and disabled-tap recovery concerns unnecessarily.

## Decision

Use an AppKit `NSTrackingArea` hosted in the panel's SwiftUI content. Keep the panel on screen and animate its frame between the configured full frame and a frame leaving only the reveal strip visible. Drive delayed retraction with a cancellable main-actor task and a pure state machine. P1 does not require Accessibility or Input Monitoring authorization for pointer tracking within its own window.

## Alternatives

- A global event tap provides system-wide pointer events but requires authorization and tap-disable handling.
- Periodic pointer polling adds unnecessary work and lifecycle complexity.

## Consequences

Pointer entry is observed only while the panel's reveal strip is available to receive tracking events. P1 does not recognize foreign-window drags. Verify edge hit testing, Spaces behavior and non-activation on physical Apple Silicon macOS.
