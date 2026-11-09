# ADR-003: Validate drag origin before pinning a window

- Status: Accepted
- Date: 2026-11-04

## Context

P2 must register a specific foreign window instance without treating a window-list hit test as a reliable drag contract. The app must fail closed for ambiguous or non-cooperating windows and must not persist runtime window IDs.

## Decision

After the user explicitly enables pinning and grants Input Monitoring and Accessibility access, use a session-level listen-only CoreGraphics event tap to observe left-button down/drag/up. The event-tap callback only queues an ordered main-queue event and returns immediately; do candidate discovery and Accessibility work outside the callback to avoid tap timeout. At mouse-down, select the topmost eligible on-screen CGWindow row under the pointer and resolve the AX hit element to its containing window by checking its window attribute or walking public AX parent/role attributes, always requiring the candidate PID. If an app exposes the hit element PID but not a resolvable AX window hierarchy, accept only when exactly one eligible CG window from that PID contains the pointer. Do not require AX and CG frames to contain the same point or be identical: apps often report different content/frame bounds. For multiple same-process windows overlapping the hit point, use matching bounds and then a unique AX title to disambiguate, otherwise reject. At mouse-up, require the same `(PID, bundle ID, CGWindowID)` tuple to remain in the session's window list, including windows temporarily off-screen during a Space or Split View transition; also require a minimum drag distance and a drop point inside the Dock panel. After a validated drop, restore the source window to its original bounds using its exact runtime identity before publishing the pinned app icon in the Dock list. Keep pinned entries in process memory only. The listen-only event tap can observe a drag but cannot replace macOS's active drag payload with an app icon or take ownership from Split View; normal drop behavior remains subject to system window management. The packaged executable's signing identifier must match its bundle identifier so macOS associates TCC decisions with the intended app; repeatable permission grants require a stable signing identity.

## Alternatives

- `CGWindowListCopyWindowInfo` alone exposes metadata but does not identify which window owns a drag gesture.
- `NSEvent` local monitors do not observe drags originating in other applications.
- Persistent runtime IDs would be invalid after process restart or window recreation.

## Consequences

Protected or non-cooperating apps and ambiguous overlapping windows cannot be pinned. macOS Split View may take ownership of a drag when it enters the system's edge-tile affordance; Dock Mini must not interfere with or bypass that system interaction. A successful drop returns the source window before showing its Dock icon, reducing the time it spends in the system-managed destination, but cannot prevent Split View from claiming the drag before the drop. Replacing the drag payload with an app icon would require owning the source drag operation, which public APIs do not provide for arbitrary foreign apps. Event taps can be denied or disabled; all tap state is explicitly stoppable and status is surfaced for retry. Cross-process drag success, TCC prompts, Split View/Space transitions and app-specific behavior require opt-in tests on physical Apple Silicon macOS.
