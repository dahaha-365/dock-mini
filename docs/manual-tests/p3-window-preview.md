# P3 manual test: window preview

Run on a physical Apple Silicon Mac with the packaged Dock Mini app and a stable signing identity. Screen Recording authorization is user-controlled; never reset or bypass TCC as part of the test.

0. In Settings, vary **Preview panel width** through its supported range. Hover pinned landscape, portrait and unusually narrow/tall windows; confirm the panel follows each captured image's aspect ratio, stays within the target display's visible area, and does not resize/jitter while the same preview remains active. Repeat with the Dock on each supported edge and on a smaller display.
0a. Disable automatic preview height, choose a panel height, and hover windows with different aspect ratios. Confirm the panel keeps the selected height, the image remains aspect-fit without cropping, and the frame is clamped to display bounds. Re-enable automatic height and confirm aspect-ratio sizing resumes.

1. Confirm a fresh install and an older configuration with no `previewMode` use **Capture when pinned** by default. Pin two distinct windows from one app. Confirm each preview shows a still image of that exact window and not the other window or full desktop.
2. Switch to **Live Preview**, hover an item, then move onto the preview. Confirm frames continue updating without a restart or blank/unavailable state and the Dock remains revealed even when the hide delay is short.
3. Move between different pinned items and confirm the preview switches to the new window; late frames from the old window must not replace it.
4. Click the displayed preview image. Confirm Dock Mini activates the exact pinned window through the normal validated activation path. Clicking loading/unavailable content or the Screen Recording settings button must not activate the target window.
5. Move outside the preview while remaining over the Dock; confirm the Dock remains revealed. Then move outside both the Dock and preview. After the short grace interval, confirm the preview panel closes, live capture stops and the Dock hides after its configured delay; re-entering should start a fresh preview. For pin-time still mode, confirm the image stays unchanged while displayed and is released after removing the pin or quitting.
6. Remove the currently previewed pin or quit the target app. Confirm the preview closes and no stale frame remains.
7. Pin a window before granting Screen Recording. Confirm pinning succeeds; hover the item to initiate capture and show a recoverable unavailable state. Grant permission in System Settings without restarting Dock Mini, then leave and re-enter the item; confirm the preview is attempted again and appears if the window is capturable. Also test a protected/system window; Dock Mini must show a generic recoverable state, must not claim the exact cause is confirmed, and the Settings action must open Screen Recording settings.
8. Quit Dock Mini while a preview is active. Confirm the capture stream stops and no window content is written to disk or transmitted.
9. Pin enough ordinary test windows to exceed the 32 MiB still-image cache, then hover an older item whose image was evicted. Confirm Dock Mini recaptures that image on demand and the retained snapshot cache stays bounded. In Live Preview, keep a preview active while the UI is busy; confirm it displays the latest frame rather than building a backlog of stale frames.

Record macOS version, signing identity, prompt outcome, app/window type, and pass/fail. Do not record window titles or screenshots of sensitive content.
