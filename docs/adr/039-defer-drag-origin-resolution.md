# ADR-039: Resolve the drag origin after the drag starts, outside the event tap

- Status: Accepted
- Date: 2026-12-04

## Context

ADR-003 decided that the event-tap callback must not do candidate discovery or Accessibility work. The
implementation did not honour that: `WindowDragMonitor` resolved the origin window synchronously at
mouse-down inside the callback, `WindowDragMonitor.handle` called `candidate(at:)`, which enumerates the
on-screen window list and then asks the process under the pointer for `kAXWindows` plus three
Accessibility attributes per window. Every left press outside the panel paid that cost, not only drags.

An Accessibility call is synchronous IPC. An application that is busy or unresponsive holds the call until
the Accessibility messaging timeout elapses, which stalls the main thread and can exceed the event tap's
time budget, so macOS disables the tap. The gesture then enumerated the session again at mouse-up to
validate the origin, a third time when pinning, and a fourth time with Accessibility calls when restoring
the window position.

## Decision

- A press is not a drag. The event-tap callback records the press point and returns. The origin window is
  resolved once the drag crosses the 8-point movement threshold, in a task that runs the enumeration and
  the Accessibility work off the main actor. It uses the newest pointer position, because a dragged window
  follows the pointer and the press point may already lie outside the moved window.
- A drop is completed in a task after mouse-up: it awaits a pending origin resolution and then hands the
  candidate to the owner. The monitor no longer validates the window itself. `AppEnvironment.pin` reads
  the session window list once, off the main actor, and returns `.stale` when the runtime tuple is gone;
  the monitor reports the same `windowNoLongerAvailable` status for that outcome as before.
- Restoring the window position resolves and animates the Accessibility window off the main actor, so the
  whole drag-to-pin gesture performs no window-system work on the main thread.
- `WindowDragSession` owns the lazy-origin rule (`needsOriginResolution`, `markOriginRequested`,
  `setOrigin`) as pure state, and the monitor exposes a `configure` seam so the gesture is unit-tested
  without an event tap and without any TCC grant.

## Alternatives

- Resolve the origin at mouse-down on a background task. The callback stays short, but every click still
  walks the window list and messages the application under the pointer.
- Keep the monitor-side `isCurrent` validation and pass its result into the pin. That keeps two session
  enumerations per drop and threads a validation flag through the protocol.
- Resolve the origin at mouse-up. The pointer is over the Dock panel by then, so the hit test would find
  the wrong window.

## Consequences

- A drop is validated a few milliseconds after the system delivered mouse-up instead of inside the tap
  callback. The set of outcomes is unchanged: pinned, already pinned, stale, no eligible origin, outside
  the dock, or below the threshold.
- The drop insertion indicator and the drag icon clear when the drop completes rather than synchronously
  at mouse-up.
- An application that answers Accessibility slowly delays the drag icon and the pin by that latency,
  without stalling the pointer, the panel or the event tap.
- A cancelled gesture never binds a late resolution: every gesture carries a generation, and a resolution
  that belongs to an ended gesture is returned to the pending drop only.
- The suite grows from 194 to 211 tests. They cover the gesture (no resolution on a press or a click, one
  resolution after the threshold, a drop before and after the resolution, a drop outside the dock, no
  eligible origin, a stale drop, a disabled tap, a press inside the panel, a second gesture), the session
  rules and the single validation of the drop path.
- Drag-to-pin against real applications still requires the physical manual matrix in
  `docs/manual-tests/p2-window-pinning.md`.
