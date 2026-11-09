# ADR-020: Global pin shortcut, native menu highlighting and preview sizing

- Status: Accepted
- Date: 2026-11-09

## Context

Users need a reliable way to pin the active window without dragging, stable hover behavior in the native menu, and control when the preview panel shape differs from the captured window.

## Decision

Keep pinned-window actions in the existing native `NSMenu` and drive custom-row selection appearance from `NSMenuDelegate.menu(_:willHighlight:)`, removing view-owned tracking areas that competed with menu tracking. Register a configurable global hotkey through Carbon's `RegisterEventHotKey` (available since macOS 10.0 in the selected SDK, within the macOS 13 deployment target) and handle its application event; do not install a global keyboard event tap or request additional Input Monitoring access. Default to Command-Option-P, provide alternate presets and an off choice, and route activation through the existing previous-foreign-app exact-window candidate validation. Keep preview height aspect-ratio adaptive by default and add an optional persisted manual height, clamped to the visible display. Add Traditional Chinese and Korean translations for all Dock Mini strings.

## Alternatives

- Add a global keyboard event tap: rejected because it adds Input Monitoring dependency and event-tap lifecycle for a keyboard shortcut.
- Use view-owned hover tracking in menu rows: rejected because it can fight native menu tracking and cause selection flicker.
- Make preview height manual-only: rejected because automatic window-proportional sizing remains the expected default.

## Consequences

Global shortcut registration can fail if another application owns the same combination; failures are logged and users can choose another preset or disable it. Shortcut behavior, native menu row highlighting and translated layouts require physical macOS verification. Manual preview height may letterbox an image whose aspect ratio differs from the panel's content area; the captured image remains aspect-fit and is not cropped.
