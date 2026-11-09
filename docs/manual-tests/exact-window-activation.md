# Exact Window Activation Manual Test

Run on physical Apple Silicon macOS with Dock Mini and Accessibility permission enabled. This test is opt-in because it targets windows in other processes.

1. Launch an app that exposes multiple ordinary windows, then enable window pinning in Dock Mini.
2. Drag two distinct windows from that same app onto the Dock.
3. Bring another app to the foreground and click the first Dock item. Confirm the first pinned window—not merely some window from its app—comes forward.
4. Repeat for the second item and confirm it raises the other window.
5. Close one pinned window, then click its stale Dock item. Confirm Dock Mini remains responsive and reports that the window is unavailable; it must not raise a different window.
6. Remove the stale item from the menu-bar panel. Confirm it disappears from the Dock.
7. Repeat with an app/window that does not support AXRaise, if available. Confirm the recoverable unavailable message appears.
8. Revoke Dock Mini's Accessibility permission and click a pinned item. Confirm the app reports the missing permission and offers Accessibility Settings from both the Dock and menu-bar panel.
9. Open several Sublime Text windows with distinct positions and titles. Use **Add Active Window** from the menu-bar item for the frontmost Sublime window; confirm it pins the window whose frame matches the focused AX window even if Sublime's AX title differs from the CGWindow name. Repeat with two overlapping, same-size Sublime windows and confirm the AX title disambiguates them; if it cannot, Dock Mini must report no active window rather than pin a different one.

AX support differs across applications. A failed AX lookup/action is expected to fail closed; repin a recreated window rather than accepting a fallback target.
