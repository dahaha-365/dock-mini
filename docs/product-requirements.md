# Product Requirements

## Product definition

Dock Mini is a small, edge-mounted window shelf for macOS. It stores references to selected live windows so users can preview and restore a specific window without searching through app windows or Mission Control.

Dock Mini must run as a single process instance. A second launch exits before creating app UI or acquiring window-monitoring resources.

## Primary user stories

1. As a user, I can choose the left, right, or bottom screen edge.
2. As a user, I see only a narrow reveal strip while the dock is hidden.
3. As a user, moving the pointer into the reveal strip reveals the dock.
4. As a user, I can drag a window from another app onto the dock to pin that exact window.
5. As a user, I can pin several windows from the same application.
6. As a user, same-app pinned windows have compact ordinal badges.
7. As a user, hovering a dock item displays a preview of that exact window.
8. As a user, clicking a dock item activates that exact window.
9. As a user, closing a pinned window removes its item.
10. As a user, I can change dock length, thickness, icon size, spacing, reveal strip and hide delay.
11. As a user, I can optionally restore a list of saved entries after relaunch and reattach each entry to a current window, automatically when the window is unambiguous and by choosing one when it is not.
12. As a user, I can clear locally saved entries and copy a privacy-bounded diagnostics report after confirming.
13. As a user, I can drag Dock Mini itself, snap it to the nearest left/right/bottom edge, and resize it from its edge.
14. As a user, I can see app icons, toggle window titles, choose live, pin-time snapshot, or no window preview (pin-time snapshot is the default), and reorder pins by dragging.
15. As a user, I can restore a dragged window to its original position, add the previously active app window from the menu-bar item, and remove pins there.
16. As a user, I can set the preview panel width and choose automatic aspect-ratio height or a manually adjusted height.
17. As a user, I can drop a window at the front or between pinned items to choose its position as it is pinned.
18. As a user, I can configure a global keyboard shortcut to pin the currently active app window.
19. As a user, I can use Dock Mini in Traditional Chinese or Korean.

## Interaction rules

- Pointer entry reveals the dock; pointer exit starts a configurable hide delay.
- When auto-hide is enabled, the hidden dock remains on screen with its configured edge reveal strip; disabling auto-hide leaves the panel revealed.
- Moving from the dock into its preview panel must not cause the dock to hide.
- The dock's reveal/hide state tracks pointer presence in both the dock and its preview; exiting the dock for the preview cancels pending auto-hide, and hiding is scheduled only after exiting both.
- A preview is opened on hover and closed on pointer exit after a short grace period.
- Preview width is configurable in Settings; height follows the captured window's aspect ratio by default, with an optional manual height and display-bound clamping.
- A configurable system global hotkey (default `⌃⌘P`) adds the previously active foreign app's current window; it uses the existing exact-window validation and Accessibility requirements. Settings supports recording a custom shortcut or disabling it and shows a warning emoji when exclusive registration reports a conflict.
- A pinned item represents a window instance, not a bundle identifier.
- Ordinal badges are computed among currently pinned windows for the same bundle identifier, in insertion order.
- If a window cannot be resolved or controlled, show a recoverable unavailable state rather than silently activating a different window.
- A user must be able to remove a pinned item manually.
- Dragging a pinned app icon outside the Dock Mini panel and releasing it removes that pinned window; dragging between pinned items continues to reorder them without activating a window on release.
- Dropping a new external window over the panel inserts it at the position indicated by the pointer along the item list; dropping before the first item pins it at the front.
- Window pinning checks existing Input Monitoring and Accessibility authorization at launch and starts monitoring only when authorized. It requests Input Monitoring only after an explicit user action in Settings; denied or unavailable access leaves pinning disabled and provides a separate System Settings recovery path.
- Settings displays current Input Monitoring, Accessibility and Screen Recording authorization status, offers Request for missing permissions and retains an Open Settings route for Input Monitoring even when process preflight succeeds, because list membership is not publicly queryable. The Input Monitoring row distinguishes process preflight from System Settings list presence and displays the running app bundle path. Status and monitoring refresh when Settings regains focus and when the app returns to the foreground.
- Pinned windows are session-only unless the user explicitly enables saved entries; never serialize runtime window IDs, PIDs, AX references, titles, bounds, or screenshots.
- A saved entry is unresolved after launch and cannot preview or activate until it is bound to a current window from that app; show distinct windows even when bounds match, and never bind it by bundle identifier alone.
- When the application of an entry is quit and started again, the entry follows the window the application shows again when that window is unambiguous: the window that still carries the title of the entry, the only window of the application that is on screen, or the only real window of the application. When the application shows several windows at the same time, the entry stays unresolved and the user chooses a window for it. The title of an entry is kept in memory only and is never written to the saved entries.
- Diagnostics are copied only after explicit consent and contain versions and state counts only; do not include window titles, bundle identifiers, screenshots, or captured content.
- Pin-time preview snapshots remain in memory only and use a 12 MiB least-recently-used cache; an evicted snapshot is captured again when its preview is requested. Snapshots are discarded on removal, mode change, or app quit.
- New and legacy configurations without an explicit preview mode default to pin-time screenshots; an explicit saved preview mode remains unchanged.
- The window preview can be turned off entirely. With previews off, hovering a pinned item shows no preview and no image is captured, while clicking the item still activates its window. Switching to "Off" closes an open preview, stops its capture session and discards the still images kept in memory; the preview panel size settings are hidden while previews are off.
- A pinned window that exists but cannot be raised right now, for example a background tab of a tabbed application, stays available in the dock panel. Clicking it brings the owning application to the front and reports that the window itself cannot be activated; the item is marked unavailable only when the window is really gone.
- A pinned window that is not on screen, for example an inactive tab, keeps its preview: a still image is captured from the window even when the window server does not show it. Live preview reports that the window is not on screen instead of waiting for a frame that never arrives.
- The dock panel shows no notice text: only the pinned items, their titles and the brand mark. Every notice, including activation errors and drag monitor statuses, is presented as a toast at the top of the screen with a level that matches the situation, so the shelf keeps a stable layout. The toast keeps the native material blur and transparency, and the level colour is applied as a light tint over it with a matching symbol.
- Every successful pin reports a success toast, whether the window was dragged onto the panel, pinned with the global shortcut or added from the menu bar.
- Dragging a pinned item outside the Dock Mini panel keeps the dragged icon and its window title visible under the pointer: the item is carried by a floating proxy that is not clipped by the panel frame, and it is released back or removed when the pointer is released. The slot the dragged item leaves is closed by the remaining items right away, and the insertion position is still shown.
- Memory use stays bounded over a working session: Accessibility elements, app icons, system symbols and the panel view trees are reused instead of recreated per query or per render, and the dock panel applies its hover state after the pointer settles. The app's own caches are bounded by cost: icons and symbols drop the least recently used entry when their byte budget is reached, the preview panel releases its captured frame when the preview ends and is reclaimed after it has been idle, and the Accessibility element of a terminated app is dropped.
- Live preview keeps at most one undelivered frame and replaces it with the newest frame when UI delivery is behind.
- Pinned window titles, bounds and availability are refreshed when the dock panel is revealed or the menu bar menu opens, and on a slow ten-second cadence while a visible panel stays open. Dock Mini does not enumerate windows in the background while idle, and switching the frontmost application does not trigger a window scan; content is only marked for refresh and picked up the next time the panel or menu is shown. A terminated app is still reported immediately because the entry loses its runtime identity.
- Moving Dock Mini uses supported AppKit window movement and tracks the pointer without requesting a redraw of unchanged panel content on every drag event; resize handles modify the dock length/thickness without changing its display or edge unexpectedly.
- While revealed, each short end resizes length, the exposed long edge resizes thickness, and its two exposed corners resize both. Explicit native cursor rectangles and matching hit zones cover the handles, including expanded left/right exposed-side strips; resize cursors appear only within these regions. Dragging blank panel material outside resize zones and window item content moves the panel after a 0.15-second long press; the cursor changes to a closed hand after activation and returns to the appropriate cursor at release. Resizing never schedules auto-hide.
- Pinned app icons are horizontally and vertically centered within their item cells for every dock orientation.
- When a bottom-edge panel is hidden, it retracts below the display and slides upward from the bottom reveal strip; left/right-edge panels retract through their selected side.
- A left/right-edge panel keeps a visible clearance from the adjacent top/bottom edge; a bottom-edge panel keeps clearance from both left/right ends. Drag resizing keeps the edge opposite the dragged handle anchored, so the panel follows the cursor while the other edge remains stationary.
- Display reconnect, wake, and login-driven system window moves must restore the saved normalized dock position without rewriting it; this applies to left, right, and bottom edges.
- The preview panel uses the standard macOS body text style for its app and window titles. Window-title capsules use a dark contrasting fill in light appearance and a light fill in dark appearance.
- The menu-bar pinned-window list shows each app icon and title, with a compact red close icon on the same row; do not use a trash icon or a separate remove menu item.
- The menu-bar menu puts “Show Dock Panel” first, followed by Add Active Window and any pinned-window rows; Settings and Quit remain at the end.
- Settings lets users select Simplified Chinese, Traditional Chinese, US English, French, German, Spanish, Japanese or Korean; the selection persists with Dock configuration and applies to Settings, menu-bar, panel, preview, and actionable status/dialog text.
- Settings window can be resized; its default content height is 1.6x the previous default, capped so the title bar and content remain on-screen. Its minimum content height is 620 points when the display allows it, shrinking to the 420-point floor on shorter displays. Its grouped form, including a borderless native footer with the centered Dock Mini app icon, copyright, and bundle version, scrolls as one area.
- After opening a privacy pane from Dock Mini Settings and closing System Settings, Dock Mini returns to the foreground and its visible Settings window becomes the key window.
- Resize cursor presentation and mouse hit testing use one AppKit edge-hit resolver and tracking area; resizing updates the panel frame without rebuilding SwiftUI content until the drag ends.
- Pinned item slots reserve a stable title row even when titles are hidden, preventing icon positions from jumping when display preferences or window data changes.

## Edge cases

- Application quits or crashes.
- Window closes while preview is visible.
- App launches a replacement window with a different runtime window ID.
- User changes Spaces or enters full-screen mode.
- Display is attached, detached, rearranged or changes resolution.
- Accessibility or Screen Recording permission is denied or revoked.
- Global event tap is disabled by macOS.
- Window belongs to a protected/system application or cannot be captured.

## Acceptance criteria

### Dock behavior
- Dock is attached to the selected edge of the selected display.
- Hidden state leaves the configured reveal strip visible.
- Hover reveals and delayed pointer exit hides.
- The dock does not steal keyboard focus during ordinary reveal.
- Dock dimensions update immediately when settings change.

### Window behavior
- A real foreign app window can be pinned by dragging it to the dock.
- Two windows from the same app create two distinct entries.
- Hover preview corresponds to the exact selected window.
- Click raises the exact selected window, not merely the owning app.
- Window close and process termination remove stale entries.

### Reliability
- Permission denial is explained and recoverable.
- Only one Dock Mini process may own the menu-bar item, dock panel, event tap and window observers; duplicate launch exits without starting parallel resources.
- A drag is accepted only when it begins on an eligible, uniquely AX-correlated foreign window, crosses the movement threshold, ends within the Dock, and the original runtime window tuple is still current.
- No private API or permission bypass is used.
- Preview capture stops when no longer needed.
- Preview frames remain in memory only; unsupported or failed captures show a recoverable unavailable state without claiming an unverified permission cause.
- Rejected pin drags provide a bounded actionable reason and never swallow system-owned Split View gestures.
- A pin missing from the current Space remains recoverable while its owning process is running; only confirmed process termination marks its owner closed.
- Multi-monitor and Space behavior is tested on physical macOS.
- Pinning through drag restores the exact window's original position before publishing its Dock Mini item when Accessibility permits; failure to restore does not invalidate the pin and must be reported. Dock Mini observes, but cannot replace, an arbitrary foreign app's native drag payload, so the in-progress window drag cannot become an app-icon drag through public APIs. Split View may claim the drag before Dock Mini receives the drop.
- Dock order changes apply to individual pinned window instances and are saved with the optional pin list.
- Menu-bar actions use a native `NSMenu`; each pinned window has an inline red close-icon button on the same row as its title, and adding a window targets the previously active foreign app, not Dock Mini itself.

### Saved entries (P5)
- Saved entries are opt-in, stored locally, and can be disabled/cleared from Settings.
- Relaunch restores unresolved entries only; an explicit user selection binds a selected current window after revalidation and duplicate checks.
- Legacy entries migrate only safe fields and drop saved window titles.
- Diagnostics disclose their fields before copying and exclude window/app identity and content.
