# ADR-041: Leaving an item stops the preview that is still on screen

- Status: Accepted
- Date: 2026-12-04

## Context

Hovering a pinned item starts its preview after a 250 ms dwell, and leaving an item closes the
preview after a 180 ms grace period. When the pointer moved from one item to another and left the
second one before its dwell elapsed, `previewExited` returned early because a start task was still
pending. Nothing closed the preview panel and nothing stopped the capture session: the panel kept
showing the first item's window while the pointer was over no item at all, and the stream kept
delivering frames until some later event stopped it. A stream that outlives the item it shows
contradicts the on-demand preview rule.

## Decision

The early-return branch of `previewExited` calls `stopPreview()`: it closes the preview panel,
releases the captured frame and reports `onStopPreview`, which stops the capture session. The
pending start task of the item the pointer just left is cancelled by the same call. The preview panel
instance itself is still reused and still reclaimed after two idle minutes.

## Alternatives

- Let the first item's preview stay on screen until the second item's preview starts. The stream
  keeps running while no item is hovered, and a slow application can keep it running indefinitely.
- Cancel only the pending start task and keep the panel. The same unattended stream remains.

## Consequences

- Sweeping the pointer across several items no longer leaves the previous item's preview on screen,
  and no capture session outlives the item it shows.
- The preview of an item the pointer left within its dwell never appears, which is the existing
  behaviour for a short hover.
- Two tests in `DockControllerPreviewTests` cover the early exit and the unchanged grace period.
