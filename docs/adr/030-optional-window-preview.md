# ADR-030: Optional window preview

- Status: Accepted
- Date: 2026-11-17

## Context

Dock Mini showed a window preview for every pinned item: either a live ScreenCaptureKit stream or a
still image captured when the window was pinned. Both modes need Screen Recording permission, both
consume memory, and both can be undesirable for users who only want a window switcher.

The preview mode picker offered "Live preview" and "Capture when pinned" only, so a user who does
not want any preview had no way to turn it off. Turning it off per item was also not offered,
because the mode is a single app-wide preference.

## Decision

The window preview has a third mode, `disabled`.

- The Settings picker offers "Off" beside the two existing modes, using the same wording the app
  already uses for a disabled feature.
- With previews off, hovering a pinned item shows nothing: no preview panel, no still capture and
  no capture session. Clicking a pinned item still activates its window, and the dock item keeps its
  icon and title.
- The preview panel width, automatic height and manual height settings are hidden while previews
  are off, because they have no effect. A short help line replaces the still-capture explanation.
- Switching to "Off" while a preview is open closes the preview panel and stops the capture
  session behind it, and clears the still images that were kept in memory.
- Pinning a window while previews are off does not capture a still image.
- The mode is stored in the existing configuration, so the preference survives relaunch. A
  configuration written before this change keeps its mode and is not affected.

## Alternatives

- Keep the preview mandatory and only offer the two capture modes. Users who do not want a preview
  had no option.
- Add a separate toggle next to the picker. Two controls describe one setting and can disagree.
- Hide the preview per item. A per-item flag complicates the dock item model and the persistence
  format for a preference that is naturally app-wide.

## Consequences

Previews can be turned off completely, which removes the Screen Recording permission requirement
from the common path and keeps no preview images in memory.

Users who turn previews off no longer see a window preview on hover; the dock item title and icon
remain the only identification. Turning previews back on restores the previous behaviour, except
that still images captured earlier were cleared and are captured again on the next preview.

The preview mode picker has three entries, so the Settings window needs slightly more room for that
row in every supported language.
