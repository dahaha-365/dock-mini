# ADR-042: Activate windows off the main actor and report a refused front request honestly

- Status: Accepted
- Date: 2026-12-04

## Context

`WindowActivationService.activate` ran entirely on the main actor. Resolving the Accessibility
window of the pinned entry reads `kAXWindows` and then the bounds, title and subrole of every
window of that application, and raising it performs `kAXRaise`. Each of those is synchronous IPC to
the application being activated, so an application that is busy held the main thread for as long as
the Accessibility messaging timeout while the user waited for a click on a dock item.

Two answers were also wrong. `NSRunningApplication.activate` returns false when macOS refuses to
bring an application forward, and that was reported as `processNotRunning`, which marks the entry
unavailable even though its window still exists. And liveness was answered in two different ways:
`NSRunningApplication(processIdentifier:) != nil` for entries and the POSIX zero-signal probe inside
the Accessibility element cache, which disagrees with it for a process that runs but is not reported
as an application.

## Decision

- The Accessibility work of an activation runs off the main actor in one detached task that resolves
  the window, repeats the lookup while the application tree settles, raises the window and returns a
  `Sendable` outcome. No `AXUIElement` crosses an actor boundary. Bringing the application to the
  front stays on the main actor, before the lookup.
- A refused front request is only an error when the process no longer runs. `WindowActivationFrontPolicy`
  decides that from liveness alone, so an application that does not come forward keeps its entry
  available; if its window cannot be raised either, the existing "cannot be raised right now" state is
  reported instead.
- Process liveness has one answer: `ProcessLiveness.isAlive`, the POSIX zero-signal probe. The
  Accessibility element cache and `isProcessRunning` both use it. Identifiers of 0 or less are process
  groups for `kill`, so they never mean one process.

## Alternatives

- Return the resolved `AXUIElement` to the main actor and raise it there. It is not `Sendable`, and
  the raise would still message the application from the main thread.
- Keep the main-actor activation and only shorten the retries. A busy application still stalls the UI
  for the length of one Accessibility round trip per window.
- Treat a refused front request as a failure but with a non-marking error. The entry would then look
  broken while it is fine, and the retry path would keep offering the window chooser for it.

## Consequences

- Clicking a dock item no longer blocks the UI on the application it activates. The activation is
  reported when the application answers.
- A process that runs but that `NSRunningApplication` does not report is no longer treated as
  terminated, so an entry is not marked "app closed" while its application is running.
- A process that exited without being reaped still counts as alive until it is reaped; the lifecycle
  observer marks the entry when the termination notice arrives.
- Liveness, the refused front request and the raise outcome are covered by unit tests. The
  cross-process behaviour still needs the physical manual matrix in
  `docs/manual-tests/p6-panel-window-actions.md`.
