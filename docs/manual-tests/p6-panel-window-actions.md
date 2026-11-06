# P6 manual test: panel, previews and menu actions

Run on physical Apple Silicon macOS. Verify with ordinary non-sensitive windows and record only scenario/pass-fail, OS and app versions.

Launch Dock Mini and confirm pin monitoring starts automatically when permissions are already granted. On a first install, confirm startup does not request Input Monitoring. In Settings, click Request and confirm macOS either presents its prompt or Dock Mini opens the Input Monitoring pane after a short unauthorized grace period. Accessibility remains a separate permission flow. After denying either permission, confirm relaunch does not repeatedly prompt and the status explains where to enable access and retry.

Launch Dock Mini twice from the same installed app bundle. Confirm only one menu-bar item and dock panel exist, the second process exits promptly, and the first instance keeps pinning functional. Quit the first instance, launch again, and confirm the lock was released.

In Settings, verify Request and Open Settings are visibly separate bordered buttons for all three permissions. Click Request with an undecided permission and confirm Dock Mini invokes the corresponding macOS request. Repeat after a prior denial; if macOS does not show a dialog again, confirm Open Settings navigates to the correct privacy pane and the UI explains this system limitation. Do not reset TCC to force prompts.

## Resize cursor and interface language

1. Reveal the panel on left, right and bottom edges. Move the pointer over each short-end, exposed-edge and exposed-corner resize zone; confirm the expected native resize cursor appears only inside those zones and returns to the arrow outside them.
2. Drag each resize zone slowly, pause mid-drag, then continue. Confirm the panel tracks the pointer without a size jump, the opposite edge stays anchored, content does not visibly jump, and the panel does not auto-hide before mouse-up. Repeat while macOS Split View is active and confirm system window snapping gestures still work outside the panel.
3. In Settings, select each supported language. Confirm Settings labels/title, menu-bar commands, panel statuses and dialogs update and remain selected after relaunch. Check for clipping at the fixed Settings window size.

1. Drag the panel body to different locations; verify it settles against the nearest left/right/bottom edge, leaves at least 24 points before the adjacent endpoint (bottom on side docks, left/right on bottom docks), and remembers edge/offset after relaunch.
2. Repeat with multi-display layouts and negative-coordinate displays; disconnect/rearrange a display after moving the panel.
3. With the panel revealed, verify resize cursors appear only over short ends, the exposed long edge and exposed corners, and return to arrow outside those hit zones. Drag both short ends and verify only length changes while the opposite end stays fixed; drag the exposed long edge and verify only thickness changes while the screen edge stays fixed; drag both exposed corners and verify length and thickness change together while the opposite corner stays fixed. Keep dragging beyond the hide delay and verify resizing does not auto-hide the panel. Icons should scale while resizing.
4. Long-press for at least 0.25 seconds on blank panel material outside resize strips and pinned item content, then drag. Verify the panel follows the pointer and settles against the closest edge; verify a short press or drag over a window item does not move the panel.
5. Select the bottom edge, reveal the panel, then move the pointer away. Verify it slides down below the display and returns by sliding up from the bottom reveal strip. Repeat with left/right edges and verify their sidewise motion remains unchanged.
6. Toggle window titles. Verify titles appear/disappear immediately in dock items while the preview continues to show both the app name and window title regardless of the setting; pinned identity remains unchanged.
7. Check the preview panel in light/dark appearance and against a bright/dark desktop. Confirm its rounded material, captured image and perimeter have no black outline or shadow halo.
8. Pin windows from multiple apps. Verify each item shows the owning app icon; reorder items by dragging in both vertical and horizontal dock orientations and confirm order survives relaunch when saved entries are enabled.
9. Move a foreign window away from its original position, pin it, and verify it returns to its previous location. Also test an app that refuses AX position changes; pinning should still complete with a recoverable message.
10. In live preview mode, verify hover starts/stops the existing on-demand stream. In pin-time snapshot mode on macOS 14+, verify the snapshot capture starts when pinning completes, remains static, and refreshes only after repinning; change mode/remove item/quit and confirm in-memory image state is discarded. On macOS 13, verify a generic unsupported/unavailable state without a crash.
11. Open the menu-bar item and confirm it uses the native menu interaction. Choose Add Active Window after switching to an ordinary app, confirm that app's previously active window is pinned, and verify each pinned row shows its app icon/title with a compact remove button on the same line. Remove one item and confirm Dock Mini does not install a separate global hotkey/event tap for this command.

Screen Recording and Accessibility permissions must be granted by the user through normal macOS Settings. Do not reset TCC or collect screenshots/content.
