# ADR-023: Settings window minimum height

- Status: Accepted
- Date: 2026-11-13

## Context

The Settings form contains multiple grouped sections and can feel cramped at the previous 420-point minimum content height. The user requested a taller overall window while preserving usability on smaller displays.

## Decision

Raise the preferred minimum content height to 620 points. Apply it consistently to SwiftUI content and the native window's resize minimum. When the display's available content area is shorter, reduce the minimum toward the existing 420-point absolute floor. Keep the default height's existing 1.6x calculation and screen-bound cap.

## Consequences

Settings remains readable and scrollable at its normal minimum size, and users can still resize it. On short displays, the minimum shrinks toward the 420-point floor. The sizing logic is pure and covered by unit tests.
