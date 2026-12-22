# ADR-045: Dock item hover feedback settles for 50 milliseconds

- Status: Accepted
- Date: 2026-12-04

## Context

ADR-031 decided that the hover state of a dock item is applied after the pointer settles, so that
sweeping across the panel does not rebuild the item list for every item the pointer passes, and it
records a settle delay of 50 milliseconds. The panel applied `hoveredWindowID` on the first hover
event instead, so the documentation described behaviour the code did not have: every item the pointer
crossed showed its action overlay and started its scrolling title.

## Decision

- `DockHoverSettle` owns the rule. Entering an item starts a 50 millisecond settle; the hover state is
  applied only if the pointer still rests on that item when the delay elapses. Entering another item
  cancels the pending settle, so the item the pointer settles on last wins.
- Leaving an item cancels a pending settle and clears an applied hover state right away, so hover
  actions never linger on an item the pointer has left.
- Starting and stopping a preview is not delayed: the preview has its own dwell and grace period, and
  the hover feedback delay must not make a preview appear later.

## Alternatives

- Leave the panel as it was and correct the documentation. That gives up the behaviour ADR-031 was
  written for.
- Settle the leave as well. Hover actions would stay on screen for an item the pointer already left.

## Consequences

- Hover actions and the scrolling title appear 50 milliseconds after the pointer reaches an item,
  which stays below the threshold of perception, and sweeping across the panel applies no hover state.
- The hit regions that follow the hovered item are reported when the settled state changes.
- `DockHoverSettle` is unit-tested with an injected delay, so the settle rule is covered without a
  panel.
