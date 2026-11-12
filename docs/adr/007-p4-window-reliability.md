# ADR-007: P4 window interaction reliability

- Status: Accepted
- Date: 2026-11-05

## Context

Dock Mini needs to report why pinning failed without swallowing system drags, use the display under the active pointer/drop, and retain recoverable state when a pinned process or window changes. Runtime window IDs are session-only and Space transitions can temporarily remove windows from on-screen lists.

## Decision

Keep the session event tap listen-only and dispatch events in order to the main actor. Use explicit drag outcomes for short movement, outside-target, no-origin, stale identity and duplicate pin; successful pin is confirmed only after a unique current `(PID, bundle ID, window ID)` revalidation. Select the target display from the CoreGraphics pointer point, convert each display's CoreGraphics bounds to its AppKit frame, reposition panels on screen-topology notifications, and keep preview placement on the Dock's current display. Observe app termination/launch/activation and active-Space changes. Mark a pin recoverably unavailable instead of deleting it when its process is alive but its window is not in the current window list; remove terminated-owner items only by explicit user action. Keep availability ephemeral and do not log titles or content.

## Alternatives

- Swallowing global events or synthesizing drops could conflict with Split View and is unsupported.
- Selecting `NSScreen.main` misplaces the dock on multi-display desktops.
- Removing a pin whenever it is absent from an on-screen list incorrectly treats Space/full-screen transitions as closure.
- Matching by title after an ID changes may select a replacement window and is not a safe automatic recovery strategy.

## Consequences

P4 behavior is implemented at source level, but multi-display, Spaces, full-screen and Split View behavior still needs physical-device validation. Public macOS APIs do not provide a complete contract for system edge tiling or every transient Space window. Users can retry an unavailable window or explicitly remove a terminated-owner item; recreating a window may require repinning.

## Amendment (2026-11-12): periodic removal withdrawn

The periodic presence check described in the 2026-11-11 amendment removed pinned windows that were still open, so it is withdrawn. Pinned items are never removed automatically. Terminated owners and unavailable windows are shown as recoverable states, and removal stays a user action (drag out of the panel, context menu, or menu-bar Remove). The earlier rule above stands.

## Amendment (2026-11-12): re-binding after the owning process exits

When the owning process exits (for example during an app update), the pinned item drops its runtime window identity and becomes a saved entry for its app again (`needsReattachment`). It is re-bound automatically when the app runs again and has exactly one eligible window, or the user chooses a window. Titles still never decide identity; a live window's title and bounds refresh the stored values on each revalidation.
