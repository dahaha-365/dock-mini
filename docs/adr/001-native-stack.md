# ADR-001: Native macOS technology stack

- Status: Accepted
- Date: 2026-11-03

## Context

Dock Mini requires edge-attached panels, global pointer interaction, accessibility-based window control and per-window screen capture.

## Decision

Use Swift, SwiftUI and AppKit, with CoreGraphics, ApplicationServices/Accessibility and ScreenCaptureKit. Keep external OS interactions behind service protocols.

## Alternatives

Electron and Tauri were rejected because this app's core behavior is tightly coupled to macOS windowing and privacy APIs.

## Consequences

The app is macOS-only. Privileged behavior requires real-device integration testing and explicit permission handling.
