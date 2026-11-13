# ADR-025: Shorter Dock panel move activation delay

- Status: Accepted
- Date: 2026-11-13
- Supersedes: ADR-009 and ADR-024 only for the panel-movement long-press threshold

## Context

The previous 0.25-second hold before panel movement made repositioning feel delayed, even after frame-update redraw work was removed. A delay is still useful to distinguish intentional panel movement from a short press on blank material.

## Decision

Reduce the panel move activation delay to 0.15 seconds. Keep the existing requirement that the gesture starts on blank panel material outside resize zones and pinned items, and preserve the current tracking, snapping, and persistence behavior. Put the delay check in a pure helper and test the before/at-threshold boundary.

## Alternatives

- Remove the hold delay: rejected because a press or short drag on blank material could move the panel unintentionally.
- Keep 0.25 seconds: rejected because it delays intentional repositioning.

## Consequences

Intentional movement begins sooner while clicks and gestures shorter than 0.15 seconds still do not move the panel. The threshold logic is unit-tested; physical mouse verification is still needed to confirm the balance between responsiveness and accidental movement.
