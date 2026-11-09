# ADR-006: Capture exact pinned windows on demand

- Status: Accepted
- Date: 2026-11-05

## Context

Dock Mini needs a live preview of the selected pinned window without persisting its pixels or capturing the full desktop. Capture must be restricted to the item's validated runtime identity and exist only while the user is interacting with the preview.

## Decision

Use ScreenCaptureKit `SCShareableContent` to resolve exactly one `SCWindow` by its current window ID and owning PID, then use `SCContentFilter(desktopIndependentWindow:)` for a low-rate, bounded-resolution stream. Keep one stream at a time. Delay startup briefly, retain it while the pointer moves between the Dock item and preview panel, and stop after leaving both. Fence stale callbacks by generation, clear the displayed frame on stop, and surface capture errors generically with a System Settings recovery action. Pin-time still capture failure is transient: do not cache it as a final result, keep the window pinned, and retry when its preview is requested again. No captured pixels or runtime IDs are persisted.

## Alternatives

- Full-display capture exposes unrelated content and is unnecessary.
- Keeping streams active between hovers wastes resources and captures when no preview is requested.
- Matching only by window ID or title risks selecting the wrong process/window when identity is ambiguous.

## Consequences

ScreenCaptureKit's window capture API is available before the macOS 13 deployment minimum. Permission evaluation occurs as part of capture; shareable-content enumeration alone is not proof of permission. Protected/system/non-cooperating windows may not be capturable. Physical Apple Silicon testing is still required for TCC prompts, permission grant recovery without relaunch, exact foreign-window pixels, and Spaces/full-screen behavior.
