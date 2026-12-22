# ADR-033: Preview a window that is not on screen

- Status: Accepted (the live-mode outcome is superseded by `docs/adr/046-live-preview-falls-back-to-a-still.md`)
- Date: 2026-11-18

## Context

A Terminal tab was pinned. After the user switched to another tab, the dock panel could no longer
produce a preview for the pinned tab, and the preview came back only when the user switched back to
the pinned tab.

The capture paths resolved their target from the shareable content that was filtered to on-screen
windows. Measured on macOS 27 with a Terminal window that has several tabs:

- `SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)` returned only the
  active tab of each Terminal window.
- The same call with `onScreenWindowsOnly: false` returned every tab, including the inactive ones.
- `SCScreenshotManager.captureImage` succeeded for the inactive tabs and returned an image in 43 to
  81 ms, while the live stream delivered no frame for them because the window server keeps no
  content for a window that is not on screen.

So the window was never missing: the capture paths simply refused to look at it.

## Decision

- A still capture resolves its target from the full shareable content, so a window that is not on
  screen can still be captured as a still. This covers the inactive tab of a tabbed application.
- A live stream keeps resolving its target from the on-screen content, because a window that is not
  on screen produces no frames. When the window exists but is off screen, the preview reports that
  with its own message instead of waiting for a frame that never arrives.
- The failure reason travels with the preview frame, so the panel can say "the window is not on
  screen" rather than the generic "preview unavailable".
- A window that is not on screen does not mark the pinned item unavailable.

## Alternatives

- Capture the whole application window when the pinned tab is not on screen. The preview would then
  show a different tab than the pinned one, which breaks the promise that a preview shows the exact
  pinned window.
- Keep the on-screen filter and accept that some windows have no preview. That is the behaviour
  that was reported.
- Wait for the window to come on screen and capture it later. The preview would be empty in the
  meantime, and the still would only exist after the user happened to show the window.

## Consequences

A pinned window of a tabbed application keeps a usable preview while another tab is active. The
image is the content the window last had, because the window server keeps no live content for a
window that is not on screen.

Live preview mode reports that the window is not on screen instead of showing an endless loading
state.

The still capture now enumerates the full shareable content instead of the on-screen subset, which
returns more windows and therefore costs slightly more per capture.
