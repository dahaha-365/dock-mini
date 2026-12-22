# ADR-046: A live preview falls back to a still when the window is not on screen

- Status: Accepted
- Date: 2026-12-07

## Context

ADR-033 made a still capture resolve its target from the full shareable content, so a window that is
not on screen — the inactive tab of a tabbed application — can still be captured as a still. It kept
a live stream on the on-screen subset, because the window server keeps no live content for a window
that is not on screen, and reported "the window is not on screen" with its own message.

In live preview mode that leaves the user without any preview for a pinned Terminal tab while another
tab is active: the panel shows only the message. The still path already showed that the window's last
content can be read in 43 to 81 ms, so the information exists; only the live path refused to show it.

## Decision

- When a live preview reports that the window exists but is not on screen, the orchestration captures
  a still of that window and delivers it as the preview frame together with the `windowNotVisible`
  reason, so the panel can annotate it.
- The panel shows the image with a note that the window is not on screen and that the image is its
  last content. The note does not take clicks, so clicking the image still activates the pinned
  window.
- When the still cannot be captured — macOS 13, or a window the window server holds no content for,
  such as a window on another Space — the existing message is kept.
- Only `windowNotVisible` falls back to a still. Any other live-preview failure is reported unchanged
  and never triggers a capture.
- This supersedes the live-mode outcome of ADR-033. Its still-capture decision and its rule that an
  off-screen window does not mark the pinned entry unavailable are unchanged.

## Alternatives

- Keep the message only, as ADR-033 chose, and tell the user to switch to the pin-time still mode.
  The user then has a preview mode that cannot preview a window they pinned, for a reason they cannot
  act on without changing a setting.
- Start the stream anyway and wait for a frame. It never arrives; ADR-033 already rejected that.
- Capture the whole application window. The preview would show a different tab than the pinned one,
  which breaks the promise that a preview shows the exact pinned window.

## Consequences

- A pinned Terminal tab keeps a usable preview while another tab is active, in both preview modes.
  The image is the content the window last had, and the note says so.
- Each hover over an off-screen window costs one still capture, the same cost as a still preview.
- The note is a new localized string in eight languages; the localization completeness check covers
  it.
- The fallback, the unchanged failures and the annotation rule are unit-tested. Capturing a real
  inactive tab still needs the physical check in `docs/manual-tests/p3-window-preview.md`.
