# ADR-009: Panel interaction and preview modes

- Status: Accepted
- Date: 2026-11-05

## Context

Dock Mini needs direct panel placement/resize, native visual treatment, app identity, reorderable pins and a still-image alternative to its live preview. The panel remains a non-activating native NSPanel, and screenshot privacy constraints prohibit persistence or network transfer of captured content.

## Decision

Route blank-material hit tests to a dedicated AppKit move view, excluding resize handles and pinned item cells; after a 0.25-second hold it tracks the drag through mouse-up and snaps/persists the final position. The global window-pin monitor ignores gestures whose mouse-down begins inside the Dock Mini panel, so repositioning the panel cannot be misreported as an unsuccessful pin attempt. Allow background movement and snap to the nearest left, right or bottom display edge after the move settles, leaving 24 points of clearance along the adjacent edge. Persist normalized edge offset with existing dock configuration. While revealed, short ends resize length, the exposed long edge resizes thickness, and exposed corners resize both with orientation-specific AppKit resize cursors. The edge opposite the dragged handle stays anchored. Empty panel material uses open/closed-hand cursors. Pinned item cells use a global-coordinate SwiftUI drag gesture and measured item frames to reorder directly without relying on `dropDestination`; release outside the panel removes the dragged pin. A bottom dock retracts below the display and reveals by sliding upward from its bottom strip. Derive icon sizing from thickness. Resolve app icons from the installed bundle at render time. Persist the title visibility and preview mode options in configuration. Pin-time still capture is the default for new or legacy configurations without an explicit saved mode; use public `SCScreenshotManager` (macOS 14+) and retain pixels only in memory. Live preview remains an optional on-demand ScreenCaptureKit stream. Restore a moved source window to its original candidate bounds only after exact tuple revalidation and supported AX position mapping. Use native MenuBarExtra menu style and expose add-previously-active-window/remove actions; do not add a global event tap just for a shortcut.

## Alternatives

- Persist preview images to disk: rejected due to sensitive window content.
- Use deprecated `CGWindowListCreateImage`: rejected; current SDK marks it deprecated from macOS 14 and obsolete from macOS 15.
- Add an always-on global keyboard monitor: deferred because it adds another Input Monitoring/event-tap lifecycle and permission scope.
- Use fixed panel screenshots/styles instead of native materials: rejected because appearance should follow macOS and avoid edge artifacts.

## Consequences

Panel movement, edge/corner resize, cursor hit testing, bottom-corner auto-hide, screen coordinate conversion, Accessibility position restoration and screenshot authorization require physical-device verification. Bottom-corner hiding is a clearance heuristic, not a query of the Dock's actual occupied region. Still capture is unavailable on macOS 13. AX position setting may fail for protected/non-cooperating windows; pinning still succeeds and reports that restoration failed. Pin-time images consume memory until removal, mode change or quit.
