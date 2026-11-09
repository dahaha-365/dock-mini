# P2 Window Pinning Manual Test

Run on physical Apple Silicon macOS; do not add it to CI because it uses macOS Input Monitoring and Accessibility permissions.

## Setup

1. Build and launch `Dock Mini.app`; confirm no blank “Dock Mini Settings” window or duplicate SwiftUI status item appears, startup only checks existing Input Monitoring and Accessibility grants, and Input Monitoring is not requested automatically.
2. In Settings, note the displayed current app bundle path and click **Request** for Input Monitoring. The request may show a macOS prompt; Dock Mini must not automatically open Settings or repeat the request. Verify status refreshes without prompting. If Dock Mini is absent from the list, click **Open Settings** even if process status says authorized, use the Input Monitoring pane's add (`+`) control to select the exact packaged **Dock Mini.app**, and enable its switch. Return to Dock Mini without restarting; confirm the displayed process authorization refreshes and monitoring retries while Dock Mini becomes active. If it does not update, select **Check Permissions & Retry**. If a pane deep link is unavailable, confirm System Settings root opens. Do not add the inner `DockMini` executable or SwiftPM process. Confirm the status distinguishes process authorization from list presence and that the Settings action remains available when process-authorized. Grant Accessibility separately. Verify the executable signing identifier is `com.dockmini.app`, matching the bundle identifier. If permission keeps appearing missing after rebuilding, package with the same stable signing identity and bundle identifier, remove only stale Dock Mini entries in System Settings, and grant the current app. `CODE_SIGN_IDENTITY` may be set to a stable Apple Development or local signing identity when packaging.
4. Confirm the status reads **Ready to pin windows**.

## Scenarios

- Drag an ordinary window from a cooperating app onto the visible Dock. Confirm one item appears in the Dock and menu-bar panel.
- Drop a window from a position far from its original location. Confirm Dock Mini restores the original window bounds before the app icon is added to the panel; if Accessibility refuses the move, pinning still succeeds with the existing recoverable status.
- Drop an ordinary window and a non-window item onto the Dock. Confirm an unrecognized drag reports a recoverable “Window not pinned” state and never creates a false item.
- Drag a second window from the same app. Confirm a second distinct item appears.
- Click the menu-bar panel's Remove action for each item and confirm the item disappears from the Dock.
- Click each pinned Dock item after switching to another app. Confirm the corresponding exact window is raised; see `exact-window-activation.md` for the stale-window scenario.
- Click without moving, drag less than the threshold, or drop outside the Dock. Confirm no item is added.
- Attempt a window from an app that denies Accessibility, a protected/system surface, or an ambiguous overlapping window. Confirm no wrong item is added and the app remains responsive.
- Drag from app title-bar chrome and from window content. Confirm both resolve to the same window when AX and CG frames differ; ambiguous overlapping windows must still be rejected.
- If AX child-to-window lookup is unsupported by an app, confirm a drag is accepted only when one eligible same-process CG window contains the origin; multiple overlapping candidates must be rejected.
- Revoke or disable Input Monitoring while the app runs, retry, and confirm the denied status and Settings recovery route.
- If macOS disables the event tap, confirm the in-progress gesture is discarded and Retry can restore monitoring.
- Quit Dock Mini during a drag and confirm no process-owned monitoring resource remains.
- With Split View active, drag a window that is not being handled by macOS's edge-tile affordance onto the Dock. Confirm an ordinary Dock drop pins it if it remains in the session window list and the original position is restored before its icon appears. Separately attempt the system Split View edge gesture and confirm Dock Mini does not steal or break that gesture. Dock Mini cannot replace macOS's in-progress foreign-window drag with an app-icon drag, and Split View may still own the gesture before Dock Mini receives a drop.
- Drag a window between Spaces while pinning and confirm transient absence from the on-screen window list does not invalidate an otherwise-current window at drop.

Window matching is intentionally fail-closed. Some applications and protected/system windows may not expose reliable AX information and are expected to be rejected. Multi-monitor behavior remains outside this P2 test.
