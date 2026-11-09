# ADR-017: Adapt preview panel geometry to window shape

- Status: Accepted
- Date: 2026-11-09

## Context

Window previews can have substantially different aspect ratios. A fixed-size preview panel either wastes space for panoramic windows or crops tall/narrow windows. Users also need control over the preview's overall size.

## Decision

Persist a configurable preferred preview-panel width in `DockConfiguration` (240–640 points, default 360). Derive panel height from the current preview image's aspect ratio, reserving space for its header and clamping extreme ratios to 0.25–4.0. Clamp final geometry to the target display's visible frame. Older configurations default to the existing 360-point presentation. Keep preview pixels transient and continue using the existing on-demand capture lifecycle.

## Alternatives

- Fixed width and height: rejected because it distorts presentation across portrait and landscape windows.
- User-adjustable width and height independently: rejected because it can introduce letterboxing or crop the exact window preview.
- Unbounded proportional sizing: rejected because extreme window shapes can cover most of a display or produce unusably small panels.

## Consequences

The width preference is backward-compatible and localized in Settings. Height may be constrained by the target display, in which case the preview fits within the available space. Physical macOS testing is required across panel edges, display sizes, and representative window aspect ratios.
