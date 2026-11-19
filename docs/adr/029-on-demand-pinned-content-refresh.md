# ADR-029: Refresh pinned window content on demand

- Status: Accepted
- Date: 2026-11-17

## Context

Dock Mini used to refresh pinned window titles, bounds and availability on a two-second timer. That
timer ran for the whole life of the app, and each pass called `CGWindowListCopyWindowInfo` once per
pinned window and asked Accessibility for a title once per pinned window.

Measured on an Apple Silicon Mac with eight pinned windows:

- one full window enumeration costs about 3 ms of wall time and allocates a candidate object for
  every window on the system (226 windows on the test machine);
- one Accessibility title lookup costs about 25 ms per app;
- the resulting pass cost roughly 250 ms of work every two seconds, and the transient allocations
  raised the process footprint from about 25 MB to 63 MB within 25 minutes.

Switching the frontmost application made the same work happen again. Every app activation
revalidated every pinned window, and the saved-window reattachment ran twice per event, each time
enumerating the window list once per saved app. Moving between apps while working therefore
multiplied the enumeration churn: the window list was walked many times per second in the exact
situation where the user is looking at pinned windows.

## Decision

Pinned window content is refreshed when the user looks at it, not on a background timer.

- The dock panel refreshes its content when it is revealed, and the menu bar refreshes it when the
  menu opens. A refresh that is requested while another one runs is coalesced into a single
  follow-up pass, and passes closer together than one second reuse the previous result.
- While the panel stays visible, a slow ten-second cadence keeps titles current. The cadence stops
  when the panel is hidden.
- An app activation, launch, termination or Space change no longer walks the window list. It only
  marks the content as stale, so the next reveal or menu opening picks up the new state.
- A terminated app is still handled immediately, because the pinned entry loses its runtime
  identity and must become a saved entry again.
- One refresh pass enumerates the window list once and matches every pinned window against that
  single snapshot. The Accessibility lookups that map app windows to real windows are only
  requested for apps that actually have a saved entry waiting to be re-bound, and the Accessibility
  title lookups run off the main actor.
- App icons are cached by bundle identifier, so rendering the panel does not decode an icon per
  item on every content change.

## Alternatives

- Keep the timer but slow it down. A timer still walks the window list while nobody is looking,
  which is the behaviour this change removes.
- Refresh only on explicit user actions. Availability of a closed window would stay wrong until the
  user clicked the item, which is confusing.
- Keep the per-pinned-window enumeration and only move the timer. The enumeration count grows with
  the number of pinned windows, so the cost stays high for the users who notice it most.

## Consequences

An idle Dock Mini no longer enumerates windows and no longer asks other apps for window titles.
Titles and availability are current when the panel or the menu bar is opened, and up to ten seconds
old while a visible panel stays open.

Window content is briefly stale between the moment a window closes and the next reveal of the
panel or menu. Clicking a stale entry still reports that the window is unavailable, so the state is
confirmed on use.

The refresh cost moved from a constant background load to the moments the user opens the panel.
A reveal now performs one window enumeration and at most one Accessibility title lookup per pinned
window whose title CoreGraphics hides, on a background thread.
