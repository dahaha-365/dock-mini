# ADR-016: Remove a pinned window by dragging its item outside the panel

- Status: Accepted
- Date: 2026-11-08

## Context

Pinned windows can already be reordered by dragging an item onto another item, and removed through menu actions. A direct drag-out gesture is a familiar complementary way to unpin an item, but it must not interfere with reorder or window activation.

## Decision

Use a high-priority global-coordinate SwiftUI drag gesture on each pinned item icon so a recognized drag wins over the button's tap-to-activate action. On each update, compare the pointer against measured item frames and reorder through the existing callback when it crosses another item. When the gesture ends, compare the current global mouse location with the Dock Mini panel frame; invoke the existing remove callback only if released outside. This removes the exact pinned entry through the established cleanup path. A release inside the panel, including after reordering onto another item, does not remove or activate a window.

## Alternatives

- Use SwiftUI `draggable`/`dropDestination` to reorder while a separate gesture detects drag-out: rejected because the two recognizers can compete and leave the item order unchanged.
- Replace item dragging with a custom AppKit dragging session: rejected because global-coordinate SwiftUI gesture tracking with measured cells meets both interactions without a new AppKit drag lifecycle.
- Remove the item as soon as the pointer exits the panel: rejected because the user may drag over/out of the boundary while arranging a reorder or return the item to the panel.
- Add a dedicated trash target: rejected because it adds persistent UI and conflicts with the direct drag-out interaction.

## Consequences

Drag-out behavior is a panel-level interaction, independent of screen edge orientation. Automatic tests cover the inside/outside geometry decision; verify drag recognition and reorder behavior with physical mouse interaction on macOS. An item dropped outside the panel is unpinned, not closed in its owning application.
