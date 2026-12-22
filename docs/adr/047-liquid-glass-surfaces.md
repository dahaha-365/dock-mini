# ADR-047: Render the toast and the dock panel with Liquid Glass

- Status: Accepted
- Date: 2026-12-07

## Context

macOS has no toast API. The app built its own notice surface (ADR-034): a borderless panel with a
visual effect view in the `.hudWindow` material and a SwiftUI capsule that carries the level tint.
The dock panel uses the SwiftUI `.regularMaterial` in a continuous rounded rectangle.

macOS 26 replaced the visual effect materials with Liquid Glass: `NSGlassEffectView` in AppKit and
`glassEffect(_:in:)` in SwiftUI, both available from macOS 26.0. The deployment target is macOS 13.0,
so both surfaces need a path for the systems before it. The preview panel also uses
`.regularMaterial`, and it streams live frames.

## Decision

- One answer for the whole app: `GlassAvailability.isAvailable` reports whether the running system
  offers Liquid Glass, and every surface asks it.
- The toast renders on `NSGlassEffectView` with the `.regular` style from macOS 26. The glass
  carries the level tint through `tintColor`, at the strength the level already defines, so the
  SwiftUI capsule that tinted the material is not drawn. Earlier systems keep the visual effect view
  and the drawn capsule. The decision itself is `ToastBackdropPolicy`.
- The dock panel renders on `glassEffect(.regular, in:)` from macOS 26 and keeps `.regularMaterial`
  before that. The blank move area stays above the surface.
- The clip of the hosting view, the surface shape and the blank move area all use
  `DockPanelBackdrop.cornerRadius`, so the three cannot drift apart.
- The preview panel keeps the material. Its live stream delivers many frames per second, and a glass
  surface has to resample the content behind it; the panel also carries its own material note over
  the image. The change there is deferred until it can be verified on a physical display.
- `effectIsInteractive` (macOS 27) and `NSGlassEffectContainerView` are not used: a toast ignores
  the mouse, and the app shows one glass surface at a time.

## Alternatives

- Keep the materials on every system. The surfaces would keep reading as imitations of the current
  system appearance on macOS 26 and later.
- Move the notices to `UNUserNotificationCenter`. It needs authorization, sits in the top right
  corner, lands in Notification Center history and is suppressed by Focus modes; pinning feedback
  and drag monitor statuses are frequent, in-the-moment feedback that does not belong there.
- `NSUserNotification`, deprecated since macOS 11.
- Convert the preview panel as well. Deferred for the reasons above.

## Consequences

Behaviour on macOS 13 to 25 does not change. On macOS 26 and later the toast and the dock panel
look different, and both need manual verification on a physical display: the dock panel sits at the
screen edge, where the glass samples the content behind it.

The glass tint uses the same `tintOpacity` per level as the drawn capsule, so the levels stay as
subtle as before and the glass keeps its refraction instead of being painted over.

The surfaces are covered by their decision seams: `ToastBackdropPolicy`, `ToastLevel.tintNSColor`
and `DockPanelBackdrop` (257 tests).
