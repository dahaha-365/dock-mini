# ADR-026: Bound preview image memory

- Status: Accepted
- Date: 2026-11-15

## Context

Pin-time previews retain one `CGImage` for each pinned window, and live preview creates frames repeatedly. Although stills are removed with their pins, retaining many pins can grow memory, while slow main-thread delivery can queue obsolete live frames.

## Decision

Retain pin-time images in a 12 MiB least-recently-used cache, charging each image by `bytesPerRow × height`. Remove entries when their pin is removed and clear the cache on preview-mode changes or app shutdown. If an image was evicted, capture it again when that pin is next previewed.

For live preview, buffer only the latest undelivered frame and schedule at most one main-queue delivery. Newer frames replace stale pending frames. Continue to stop the `SCStream` when the preview ends.

## Alternatives

- Keep every pin-time image until its pin is removed: rejected because memory would grow with the number of pins without a predictable bound.
- Queue every live frame for main-thread delivery: rejected because slow UI processing can retain a backlog of obsolete pixel buffers.
- Persist screenshots or move them to a disk cache: rejected because window pixels must remain transient and local.

## Consequences

The retained pin-time image cache is bounded to approximately 12 MiB (each snapshot at the 640×480 capture cap is about 1.2 MiB decoded, so the bound keeps roughly nine stills), excluding the currently displayed image, in-flight capture buffers, and framework overhead. Evicted stills may need to be recaptured on hover and can fail if permissions or window availability change. Live preview may skip intermediate frames under backpressure, preferring freshness to playback completeness. Physical memory behavior and capture recovery require manual verification on Apple Silicon macOS.

Live-preview frame conversion (Core Image `CGImage` from each `CMSampleBuffer`) reuses one shared static `CIContext` across stream outputs instead of building a new Metal-backed context per hover session, following Apple's guidance to create a `CIContext` once and reuse it.
