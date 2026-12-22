# ADR-049: Reattachment offers only addressable standard windows, including Stage Manager presentations

- Status: Accepted
- Date: 2026-12-22

## Context

Two reattachment failures showed up on macOS 27 with Stage Manager enabled.

- **Activity Monitor offered a background window.** Activity Monitor reported no Accessibility
  standard windows (`kAXWindowsAttribute` returned an empty array), while the CoreGraphics window
  list still contained two real-sized off-screen surfaces: a 500×500 untitled background window and
  a 1143×758 window titled “活动监视器”. `WindowDiscoveryService.reattachableCandidates` fell back to
  every real-sized CoreGraphics window when the Accessibility list was empty, so the chooser offered
  the background surface. The entry bound to it, but clicking it later found no addressable
  Accessibility window and only reported that the window could not be activated.
- **Spotify could not be restored.** With Stage Manager on, Spotify's window was presented only as a
  strip thumbnail (145×154 in the strip) while Accessibility reported the real window (1488×1004).
  `WindowReattachmentResolver.standardWindowCandidates` matched only by bounds or a close geometric
  proxy (a quarter of the Accessibility frame's perimeter), so the thumbnail matched neither. The
  candidate list was empty and both automatic reattachment and the manual chooser failed.

## Decision

- When Accessibility is trusted, an application's Accessibility standard windows are the source of
  truth for reattachment choices. If the application reports no standard window, no CoreGraphics-only
  surface of it is offered: such a window has no addressable Accessibility window and cannot be
  raised when it is clicked later. The fallback to real-sized CoreGraphics windows remains only when
  Accessibility is unavailable (not trusted).
- `WindowReattachmentResolver.standardWindowCandidates` keeps its bounds and close-proxy matching
  and additionally pairs an Accessibility standard window that matched no real CoreGraphics window
  with its Stage Manager presentation: an on-screen CoreGraphics window of the same process scaled
  down on both sides to at most 0.75 of the Accessibility frame. When both sides report a title the
  titles must agree; when a title is missing only a sole scaled-down window is accepted; a title that
  disagrees is never matched. The rule lives in `StageManagerPresentationResolver.match(for:among:)`.
- The same pairing is used when activation maps an Accessibility window back to its CoreGraphics
  window (`WindowCandidateResolver.addressableCandidate`), so clicking an entry bound to a strip
  thumbnail raises the real window. A thumbnail below `minimumWindowSide` still counts once paired
  with a standard window; unrelated small or helper windows are never offered.
- Reattachment never filters by `isOnScreen`: windows on other Spaces or stages stay valid choices,
  as before.

## Alternatives

- Filter choices by `isOnScreen`. Rejected: off-screen Finder windows must remain selectable, and a
  Stage Manager strip thumbnail is on screen while the real window is not.
- Keep the all-real-windows fallback when the Accessibility list is empty. Rejected: it offers
  background or stale surfaces that the application cannot address, which is the reported failure.
- Offer only the largest window of an application. Rejected: applications can show several real
  windows of different sizes.
- Match thumbnails by frame ratio alone. Rejected: an on-screen helper window scaled down next to a
  real window could be paired; titles decide when present and otherwise only a sole pair is accepted.
- Detect Stage Manager through private APIs or preference domains. Rejected by the product rules.

## Consequences

- An application that reports no standard window, such as Activity Monitor with its window closed
  and stale CoreGraphics surfaces left behind, offers no reattachment choice until it exposes a real
  window again. Its stale surfaces are no longer selectable and clicking no longer dead-ends on an
  unaddressable binding.
- Under Stage Manager, a single Spotify window is eligible through its strip thumbnail and binds
  automatically; clicking the entry raises the real window. Preview behavior stays as decided in
  ADR-048.
- When several windows exist, pairing needs titles. Without titles only a sole scaled-down
  presentation is matched; an ambiguous set is left unresolved instead of guessed.
- The suite grows from 269 to 282 tests: empty Accessibility lists offer no choices, the untrusted
  fallback is preserved, only standard windows are offered, Stage Manager thumbnails match their
  Accessibility window (including below the minimum side, wrongly titled, ambiguous duplicates and
  mixed real-plus-thumbnail sets), and activation resolves titled, hidden-title, conflicting-title
  and ambiguous presentations.
