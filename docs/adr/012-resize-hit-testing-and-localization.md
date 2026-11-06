# ADR-012: Stable panel resize hit testing and interface language

- Status: Accepted
- Date: 2026-11-06

## Context

The resize cursor regressed intermittently because cursor rectangles and an overlay view did not consistently share the same hit-test path. Rebuilding the SwiftUI root during a drag also introduced visible content movement. The interface additionally needs a user-selectable set of common languages without making operating-system permission or capture behavior appear more certain than it is.

## Decision

Use one AppKit child view as the authoritative resize hit-test and cursor-update surface. A full-view tracking area updates the cursor through the same resize-handle resolver used by hit testing; the child view handles mouse-down only in resize zones and lets SwiftUI controls and the blank-area move view receive events elsewhere. During resizing, update the NSPanel geometry and persist each resulting configuration, but do not replace the SwiftUI root until mouse-up. Accumulate event deltas for the active resize session without wall-clock heuristics. Keep pinned item layout slots stable when titles are hidden.

Persist the selected interface language in the existing Codable Dock configuration and translate interface text for Simplified Chinese, US English, French, German, Spanish and Japanese. AppKit alert wording and recoverable pin/activation messages use the same translation catalog. Native system permission surfaces remain controlled by macOS and cannot be localized by Dock Mini.

## Alternatives

- SwiftUI cursor modifiers or overlapping cursor overlays: rejected because event hit-testing can be intercepted by sibling/hosting layers.
- Rebuild the SwiftUI root continuously during drag: rejected because it causes avoidable view/layout churn.
- Depend solely on system locale: rejected because users explicitly need a language selector.

## Consequences

The AppKit resize view must remain attached to the hosting view and be resized with its bounds; mouse behavior and cursor appearance still require physical macOS verification. Manual checks must cover all three edges and Split View. Translation completeness is unit-tested, but localized layout and native macOS-owned prompts require manual review.
