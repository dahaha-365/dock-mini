# P4 manual test: window interaction reliability

Run on physical Apple Silicon macOS with a stable signing identity. Do not reset or bypass privacy permissions.

## Drag and diagnostics

1. Launch Dock Mini and confirm it attempts to enable pinning automatically. When authorized, pin an ordinary app window by dragging its title bar onto Dock Mini; verify exactly one item appears. If permissions are missing, grant them in Settings and use Check Permission & Retry.
2. Drop the same window again. Verify no duplicate appears and the dock reports that the window is already pinned.
3. Drag an app window away from the Dock and release. Verify it is not pinned and no misleading pin-attempt error appears; drop-target rejection is bounded debug diagnostics because macOS provides no reliable intent signal.
4. Click an item without dragging and move less than the drag threshold; ensure ordinary clicks do not create a spurious pin error. A below-threshold motion is recorded only as a debug reason.
5. Drag toward a macOS Split View edge tile. Verify macOS retains its tiling behavior and Dock Mini does not suppress or fake a successful pin.
6. Exercise inaccessible/ambiguous windows and close a window mid-drag. Verify rejection is recoverable and no replacement window is pinned.

## Displays and Spaces

1. Attach two displays arranged left/right and above/below; move pointer to each and reveal the dock. It should use the pointer's display, including displays with negative coordinates.
2. Drag onto Dock Mini on a non-primary display. Verify hit testing and panel placement agree.
3. Hover a pinned item on each display; verify preview is positioned near the dock, within that display's visible frame.
4. While running, rearrange displays, change resolution, and disconnect the selected display. Verify the dock repositions safely and preview remains bounded.
5. Move a pinned window between Spaces, use Split View, and enter/exit full screen. If the exact tuple is temporarily absent, confirm the item remains and is marked unavailable; if the system still reports it in the session list, it may remain available. Activation and preview must never target a replacement and should recover when the exact window is visible again.

## Lifecycle and permissions

1. Quit an app with pinned windows. Verify its items are marked “App closed” and remain explicitly removable.
2. Reopen the app. A newly created window must not silently replace the old pinned identity; repin if needed.
3. Change Spaces/activate unrelated apps and confirm still-running pinned windows are revalidated without title-based substitution.
4. Revoke Input Monitoring or Accessibility, return to Dock Mini and retry. Verify monitoring stops or reports the correct recoverable permission state.
5. Quit Dock Mini during monitoring/preview. Verify event tap, workspace observers and capture stream are stopped.

Record macOS version, display arrangement, Space/full-screen mode, signing identity, and pass/fail. Do not record window titles or content screenshots.
