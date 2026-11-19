# ADR-031: Bound the memory a session accumulates

- Status: Accepted
- Date: 2026-11-17

## Context

A Dock Mini instance that ran for half a day reached a physical footprint of 64.7 MB while doing
almost nothing: the process was idle and its CPU time was flat. The growth was proportional to how
much the user interacted with the dock panel, not to elapsed time alone.

The heap was analysed with `heap`, `leaks` and `vmmap` on the running process:

- `leaks` reported **no leaks**: every block was reachable, so this was not a lost reference.
- The live heap grew from about 70,000 objects (8.6 MB) to 247,000 objects (30.5 MB). The extra
  objects were SwiftUI and AppKit runtime state: closure contexts, Objective-C method-cache
  buckets, SwiftUI accessibility stores and CoreSVG symbol drawings.
- The footprint was about twice the live heap, because about 18 MB of freed malloc pages were never
  returned to the system. The footprint therefore recorded the highest transient allocation the
  process had ever made, not the memory it was using.

Two measured drivers were found and fixed.

**Accessibility elements.** Creating an `AXUIElement` registers client-side bookkeeping with the
Accessibility server that the system does not release. Measured in isolation: 1,600 attribute reads
that each created a fresh application element grew the process by 1.0 MB (about 640 bytes per
element), while the same reads reusing one element per app grew it by 0.0 MB. Dock Mini created one
element per pinned window on every refresh, so the cost scaled with the number of pins and the
number of refreshes.

**View tree rebuilds.** The dock panel replaced its hosting view's root view on every content
update, and the preview panel did the same on every update, which in live preview mode is every
frame. Both panels were also destroyed and recreated on every hover. Measured in isolation: 300
root-view swaps of a panel with SF Symbols grew the process by 0.7 MB, while 300 updates through an
observable model grew it by 0.0 MB.

## Decision

- Accessibility application elements are cached per process and reused. See
  `DockMini/Services/WindowDiscovery/AXApplicationCache.swift`.
- The dock panel content is driven by an observable model, so SwiftUI diffs the existing tree
  instead of rebuilding it on every update.
- The preview panel content is driven by an observable model as well, so a live preview updates the
  image without rebuilding the panel for every frame.
- The preview panel instance is kept and hidden instead of being destroyed and recreated per hover.
- The hover state of a dock item is applied after the pointer settles, so sweeping across the panel
  does not rebuild the item list for every item it passes.
- App icons and system symbols are cached, so rendering the panel does not decode or draw them
  again for every render.

## Caches Dock Mini owns

The caches above belong to the app, so they can be invalidated. They are bounded rather than
unbounded:

- The app icon and system symbol caches are limited by decoded bytes (2 MB and 512 KB) and drop the
  least recently used entry when the limit is reached. Measured cost of an app icon is 32 KB, so the
  icon cache is a small budget rather than a memory problem.
- The Accessibility element cache holds one element per live app and drops the element of an app
  that terminates.
- The pin-time still images stay in the existing 12 MiB least-recently-used cache described in
  `docs/adr/026-bounded-preview-image-memory.md`.
- The preview panel releases its captured frame as soon as the preview ends, because a still is
  about 1.2 MB and the hidden panel keeps a second copy in its material backing store. The panel
  itself, with its hosting view and SwiftUI tree, is reclaimed after two minutes without a preview
  and recreated on demand.

Measured effect of releasing the preview frame: the footprint after repeated interaction dropped
from 24.3 MB to 23.0 MB.

## Caches the frameworks own

SwiftUI, CoreAnimation and the Objective-C runtime keep their own caches: view state, layer trees,
symbol artwork, method cache buckets and accessibility stores. They are reachable from the
framework and there is no supported API to evict or inspect them, so a least-recently-used policy
cannot be applied to them. The lever that exists is to stop producing them, which is what the
model-driven panels and the cached images do.

The footprint is also larger than the live heap because freed pages are not returned to the
system. `malloc_zone_pressure_relief` is a public Darwin API for that, but it only releases pages
that were never touched: measured on this machine it released 0 bytes for a 30 MB burst of
allocations that were freed again. There is no supported way to return those dirty pages, so the
footprint keeps the high-water mark of the largest burst the process made.

## Alternatives

- Extracting each dock item into an equatable view, so SwiftUI skips the items that did not change.
  Measured, it filled the caches with more objects than it saved (the first interaction grew the
  heap by 39,000 objects) and did not lower the steady-state footprint, so it was not adopted.
- Periodically returning freed pages to the system. It hides the symptom and fights the allocator.
- Polling less often. The remaining growth was already bounded; the cost was in the work done per
  interaction, not in the frequency.

## Consequences

Under the same interaction load, the process reaches a steady state instead of growing: after the
first interaction pass the live heap and the footprint stay flat, while the previous behaviour
climbed with every pass and reached the tens of megabytes over a working day.

The preview panel now keeps its state between hovers, and the dock item hover feedback appears
after a short settle delay of 50 milliseconds, which is below the threshold of perception.

Accessibility lookups keep one element per app for the lifetime of the process. That is a small,
bounded cache.
