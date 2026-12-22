# ADR-040: Refresh and reattachment read the session once, off the main actor

- Status: Accepted
- Date: 2026-12-04

## Context

A pinned-content refresh runs when the dock panel is revealed and when the menu bar opens, so the
content is current when the user looks at it. The refresh called `windowSnapshot` synchronously on
the main actor, and that call enumerates the whole session window list and then asks every
application whose entries wait for a window for its Accessibility standard windows. An Accessibility
call is synchronous IPC: an application that is busy holds the call until the messaging timeout
elapses, which stalls the main thread while the panel is being revealed.

The protocol also still declared three synchronous enumeration requirements
(`visibleWindowCandidates`, `allWindowCandidates`, `reattachableWindowCandidates`) that no caller
used. "One enumeration per pass" was therefore a convention rather than something the protocol
enforced, and the global-shortcut path still resolved the frontmost window on the main actor.

Separately, `applyPinnedContent` only resolved entries whose availability was `.available`. An entry
marked `.windowUnavailable` was never resolved again: not when its window existed again, and not when
the application recreated a window that still carried its title. The user could only remove the entry
and pin the window again. Retrying such an entry reported an error the user could not act on, and
manual reattachment was offered for entries waiting for a window but not for an entry whose
application had replaced its window.

## Decision

- `windowSnapshot(forBundleIdentifiers:)` is the only entry point that reads the session for a
  refresh or a reattachment, it is `async`, and the enumeration, candidate building and the
  Accessibility lookups that map app windows to real windows run off the main actor. The three unused
  synchronous enumeration requirements are removed. `frontmostWindowCandidate` is `async` and
  off the main actor as well, so the global shortcut never blocks the UI.
- Every entry that still carries a runtime identity is resolved again on each pass, not only the
  available ones. A window that exists again restores the entry to `.available`; a recreated window
  is followed when it is the one window of that process that still carries the entry's title; when
  neither holds, the entry keeps its state and its identity, so an unrelated window is never bound
  silently.
- Manual reattachment accepts every entry that is not bound to a current window, including an entry
  whose application replaced its window. Retrying an entry whose process runs but whose window is gone
  falls back to that reattachment, so the user picks one of the application's windows instead of
  reading an error.
- Automatic reattachment is asynchronous and guarded by an in-flight flag. The synchronous version
  relied on the second request finding no waiting entry; once the snapshot is awaited, the entries are
  still waiting while a pass runs, so the guard is what keeps startup from enumerating twice.
- The window chooser is reached through an injectable `chooseWindow` seam whose default is the
  alert-based chooser, so the orchestration is covered without a modal alert and without any TCC grant.

## Alternatives

- Keep the synchronous entry points and wrap the call sites in tasks. The protocol would keep
  advertising enumerations that a future caller could run on the main actor.
- Clear the runtime identity of an unavailable entry and turn it into an entry waiting for a window.
  That loses the title the re-binding rule needs and turns "the window is back" into a manual choice.
- Re-bind by title automatically when a retry fails. That contradicts the rule that an ambiguous
  window is never selected automatically, so the choice stays with the user.

## Consequences

- Revealing the panel and opening the menu bar no longer block the main thread on the window list or
  on another application's Accessibility response. Entries update a moment later instead of during the
  reveal; they are never older than before.
- Retrying an entry whose application runs but whose window is gone now opens the window chooser.
  Cancelling it leaves the entry unchanged and shows no error.
- An entry that keeps its runtime identity while unavailable is resolved again on every pass, so the
  entry recovers on its own once its window is back.
- The suite grows from 211 to 221 tests: refresh of an unavailable entry (restored, re-bound by
  title, kept when the window is gone), retry falling back to the chooser, manual reattachment of a
  restored entry, automatic reattachment after the snapshot, and the in-flight guard.
- Cross-process behaviour against real applications still requires the physical manual matrix in
  `docs/manual-tests/p4-window-reliability.md` and `docs/manual-tests/p5-saved-windows.md`.
