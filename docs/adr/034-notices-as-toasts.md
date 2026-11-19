# ADR-034: Report notices as toasts instead of panel text

- Status: Accepted
- Date: 2026-11-18

## Context

The dock panel showed notices inside the shelf itself: the activation error with a link to the
Accessibility settings, and the drag monitor status such as "Allow Dock Mini in Input Monitoring
settings". Those texts appeared between the pinned items, shifted the layout of the shelf and
stayed there while the panel was visible.

The panel is a shelf of icons. Text in it is neither an item nor a control, and it competes with
the icons for a very narrow space.

The app already had a notice surface: the toast, a short non-interactive capsule at the top of the
screen. It was used for pinning results but had no severity.

## Decision

- The dock panel shows no notice text. Only the pinned items, their titles and the brand mark
  remain.
- Every notice is presented as a toast at the top of the screen, with a level that decides the
  symbol, the tint and the background: information, success, warning and error.
- The toast background is an AppKit visual effect view, so the system renders the material and the
  rounded edge stays smooth. A SwiftUI material inside a transparent panel leaves a dark rim where
  the corner antialiasing blends with the panel background, so the level colour is layered over the
  AppKit material as a light tint instead.
- Every successful pin reports a success toast, whichever way the window was pinned: a drag onto the
  panel, the global shortcut or the menu bar entry.
- A drag monitor status is reported through a callback, and its owner maps the status to a level:
  permission and monitoring problems are errors, drop problems are warnings, neutral states are
  information.
- Activation failures are errors, except a window that exists but cannot be raised, which is a
  warning because the pinned item stays available.
- A closed app is marked with a symbol badge on its item instead of a text label.

## Alternatives

- Keep the text in the panel and only move the errors to toasts. The panel would still carry
  notices, and the same message would appear in two places.
- Make the toast interactive so it can offer the Accessibility settings action. A toast is brief
  and non-interactive by design; the Accessibility settings remain reachable from the Settings
  window.
- Show notices only in the menu bar list. The menu is not open while the user works with the dock,
  so the notice would be missed.

## Consequences

The shelf keeps a stable layout: notices no longer push the items around, and the panel width
does not depend on the length of a message.

A notice is visible for a fixed short time instead of staying in the panel, so a message that
needs to be read twice has to be triggered again. The activation error that used to offer a button
for the Accessibility settings now points to the Settings window, which already has that action.

The tint strength per level is low on purpose. A stronger colour would stop the material from
reading as a material and would make the text harder to read in the light appearance.

The success toast on pinning appears for every pin, so a pin made by dragging a window onto the
panel is confirmed the same way a pin made with the shortcut is.

The preview panel is a separate surface and keeps its own inline status, because that text
describes the preview content itself: it loads, it is unavailable, or the window is not on screen.
