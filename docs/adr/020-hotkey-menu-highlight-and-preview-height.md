# ADR-020: Global pin shortcut, native menu highlighting and preview sizing

- Status: Accepted
- Date: 2026-11-09

## Context

Users need a reliable way to pin the active window without dragging, stable hover behavior in the native menu, and control when the preview panel shape differs from the captured window.

## Decision

Keep pinned-window actions in the existing native `NSMenu` and drive custom-row selection appearance from `NSMenuDelegate.menu(_:willHighlight:)`, removing view-owned tracking areas that competed with menu tracking. Apply the selection material only to the menu-designated highlighted row, clearing it when AppKit reports no highlighted item. Register a configurable global hotkey through Carbon's `RegisterEventHotKey` (available since macOS 10.0 in the selected SDK, within the macOS 13 deployment target) and handle its application event; do not install a global keyboard event tap or request additional Input Monitoring access. Default to Control-Command-P, support user-recorded modifier-plus-key combinations and disabling, request exclusive registration to detect conflicts, and show a warning emoji for a conflict. Route activation through the existing previous-foreign-app exact-window candidate validation. Keep preview height aspect-ratio adaptive by default and add an optional persisted manual height, clamped to the visible display. Add Traditional Chinese and Korean translations for all Dock Mini strings.

## Alternatives

- Add a global keyboard event tap: rejected because it adds Input Monitoring dependency and event-tap lifecycle for a keyboard shortcut.
- Use view-owned hover tracking in menu rows: rejected because it can fight native menu tracking and cause selection flicker.
- Make preview height manual-only: rejected because automatic window-proportional sizing remains the expected default.

## Consequences

Global shortcut registration can fail if another application has registered the same combination exclusively; Settings shows `⚠️` for that reported collision and lets the user record a new combination or disable the shortcut. Carbon does not expose an API to enumerate every app or system-reserved key binding, so the warning reflects registration errors macOS reports, not a complete conflict inventory. Shortcut behavior, native menu row highlighting and translated layouts require physical macOS verification. Manual preview height may letterbox an image whose aspect ratio differs from the panel's content area; the captured image remains aspect-fit and is not cropped.
