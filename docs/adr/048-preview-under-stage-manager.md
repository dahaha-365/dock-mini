# ADR-048: Preview under Stage Manager — refuse thumbnails and keep the last live frame

- Status: Accepted
- Date: 2026-12-22

## Context

With Stage Manager on, the window server presents the windows of other stages in states that the
capture paths did not know about. Measured on macOS 27 with Stage Manager enabled:

- **Strip thumbnails.** A window shown in the strip keeps its own identity (window ID and process),
  is reported as on screen, and carries the thumbnail's frame (for example 161×181 for a window
  whose real frame is 1676×1049). `SCScreenshotManager` and `SCStream` return the skewed thumbnail
  on a black field for it. Setting the output size to the real frame only draws that thumbnail on a
  larger black canvas. Accessibility still reports the window at its real frame.
- **Parked windows of other stages.** They are off screen with a small frame (for example 240×150
  off screen), and capture fails with `SCStreamErrorDomain` -3811. Accessibility still reports the
  real frame.
- **The current stage's windows that are merely hidden behind another window** are off screen at
  their real frame and still capture real content, as do inactive tabs of tabbed applications.
- No public API returns the real content of a window that Stage Manager presents as a thumbnail or
  parks in another stage.

The capture paths resolved their target only by window ID and process and sized it from the window
server's frame. In live preview mode a strip window therefore streamed the tilted thumbnail as if it
were the window, while a parked window surfaced as a generic failure.

## Decision

- A window is recognised as a Stage Manager thumbnail from the gap between the window server's frame
  and Accessibility's frame for the same window: an Accessibility standard window whose title matches
  the window's reports both sides at most 0.75 of its real frame, and no matched Accessibility window
  already sits at the reported frame. The decision is the pure `StageManagerPresentationResolver`;
  `AccessibilityWindowReader` reads the frames off the main actor.
- `WindowCaptureService` refuses to stream or capture such a window and reports `windowNotVisible`.
  A still capture that fails for a window that is not on screen also reports `windowNotVisible`
  instead of a generic failure, so a parked window reads as "not on screen" rather than "unavailable".
  Off-screen windows are never refused up front: when the window server still holds their content
  (an inactive tab, a window hidden behind another), the capture succeeds and is shown with the
  existing note.
- In live preview mode `DockController` keeps the last frame each preview showed for every pinned
  window in memory, in a 12 MiB LRU cache like the pin-time stills. The cache is dropped with the
  pin, on a preview mode change and on close, like the pin-time stills, so only one of the two
  preview caches is populated at a time.
- When a live preview delivers no image and reports `windowNotVisible`, the last frame is shown with
  the existing "the window is not on screen, this is its last content" note; without a last frame the
  existing message is kept. Any other failure never shows the cached frame.
- Recognition needs Accessibility. Without it the thumbnail is not detected and the capture path
  behaves as before.

## Alternatives

- Keep showing the Stage Manager thumbnail. Rejected: it is a skewed miniature, not the window.
- Capture the window at its real size or aspect by raising the output size. Measured: same tilted
  thumbnail, larger black field.
- Start a stream anyway and wait for a frame. It never comes; rejected already in ADR-033.
- Show the "not on screen" message only. Rejected in favour of the last-frame fallback, which keeps a
  usable preview for a window the session saw before it was staged.
- Detect Stage Manager from the WindowManager windows placed over the strip or from its preference
  domain. Rejected: undocumented window-server detail and another app's preferences, not a public
  contract.

## Consequences

- A window in the Stage Manager strip or in another stage no longer shows the tilted thumbnail. It
  shows the last live frame this session captured, annotated as its last content, or the "not on
  screen" message when the session has none.
- Live preview retains up to 12 MiB of last frames while previews are on. `docs/adr/026`'s 12 MiB
  bound covers pin-time stills; the two caches are never populated together because a mode change
  clears both.
- A window hidden behind another window in the current stage keeps its real still preview with a
  note, the same path as an inactive tab.
- The resolver and the fallback rule are unit-tested (269 tests). Capturing under Stage Manager needs
  the physical check in `docs/manual-tests/p3-window-preview.md` item 14.
