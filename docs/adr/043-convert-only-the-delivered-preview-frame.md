# ADR-043: Convert only the preview frame that is delivered

- Status: Accepted
- Date: 2026-12-04

## Context

A live preview delivers sample buffers faster than the consumer drains them, so frames are coalesced:
a newer frame replaces the pending one while the consumer is busy. The stream output converted every
sample buffer into a `CGImage` first and coalesced afterwards, so a frame that was about to be
replaced still cost a full `CIContext` render before it was thrown away. With a busy UI, most
renders were wasted work on the frame-handling queue.

## Decision

- Frames are coalesced as pixel buffers, and only the frame that a delivery cycle actually delivers is
  converted into an image. Conversion stays on the frame-handling queue, never on the main queue.
- `CoalescingFrameDelivery` owns the rule: it keeps the newest pending source, schedules one
  conversion per cycle, and drops a cycle whose conversion fails. It is generic over source and
  delivered type, so the rule is unit-tested with an injected transform instead of a real stream.

## Alternatives

- Convert on the main queue inside the delivery block. It moves the render onto the UI thread, which
  is worse than rendering a few wasted frames off it.
- Lower the stream's frame rate. It drops frames even while the consumer is idle and does not remove
  the wasted renders.

## Consequences

- A busy consumer costs one render per delivered frame instead of one per produced frame; the newest
  frame still wins, so the preview shows the latest content.
- The pending pixel buffer is retained until its conversion runs and released afterwards.
- The preview's stale-frame fencing and the single-stream ownership are unchanged.
