# Changelog

All notable project changes are documented here. Codex-authored commits add an entry under `Unreleased` and include the `Agent: Codex` commit trailer.

## Unreleased

- Choose the dragged window by its Accessibility frame when overlay windows (common in Chrome) sit above it, so those windows can be pinned.
- Keep the scroll viewport at full panel width so close badges are never clipped on thin vertical panels; hide scrollbars.
- Move the close badge's center 50% of its size down and right from the icon's top-left corner.
- Show window titles under icons at all times, scrolling them as a marquee while the item is hovered.
- Keep the resize zone to the free band around thin panels' items so it no longer overlaps icons.
- Show hover titles below the icon inside the panel, without taking layout space or hit area.
- Re-render icons live while resizing the Dock panel.
- Center the close badge exactly on the icon's top-left corner.
- Count only real windows (not helper or status windows) when restoring saved entries, auto-binding single-window apps, and listing choices with foreground windows first.
- Give pinned icons priority over the resize zone so thin panels keep full icon hit areas.
- Animate the Dock panel's snap to a new edge after it is moved.
- Show hover titles in a floating label outside the panel, beside the icon's center line, so they no longer overlap icons or take layout space.
- Show the pinned window's app icon in the choose-window dialog instead of the Dock Mini icon.
- Scroll long hover titles continuously like a marquee, driven by a per-frame timeline instead of SwiftUI animations that the panel suppresses.
- Cap hover title capsules at 1.5x the icon size so long titles scroll inside the panel on every edge.
- Remove the "Activate window" tooltip from pinned items.
- Size the hover title capsule to its text, and scroll titles that exceed the maximum width.
- Center bottom-edge items on the panel's center line by centering the scroll content on both axes.
- Show window titles as a floating label on hover, so bottom-edge icons are strictly vertically centered.
- Size the preview panel from the actual image and content padding, so its height matches the preview area.
- Remove the duplicate close badge so each pinned item shows one.
- Center the icon and title block vertically in a bottom-edge Dock panel.
- Align the preview panel with the hovered icon's center line on the side nearest the icon.
- Fix unresponsive "Choose Window" and "Try Again" actions: they now float over the icon on hover, take no layout space, and are no longer disabled by their parent button.
- Place the red close badge at the icon's top-left corner, and shrink each item's hit region to the icon column so empty panel space remains draggable. Item hit regions now follow the real layout instead of hand-computed positions.

- Show a red close button at the top-left of a pinned item on hover instead of text remove buttons.
- Grow the Dock panel along its edge when pinned items do not fit, keep edge clearance at the maximum length, and scroll the items beyond that.
- Bind restored saved windows automatically when their application has exactly one eligible window; ambiguous cases still require a choice. Menu-bar rows now show the unresolved or unavailable state.
- Default the Settings window height to 66% of the screen height (minimum 420 points).
- Group Settings into General, Dock Layout, Preview, Auto-Hide, Window Pinning, Permissions, and Saved Windows.
- Default the interface language to the best match for the system language, with English (US) as the fallback; the language list shows the system match first, then English (US).
- Fix dropping a window into the Dock panel always appending it: the panel now computes the insertion index from its own item frames.
- Make a pinned item follow the pointer while it is dragged to reorder, while the other items animate into place.
- Add an Open at Login setting backed by `SMAppService.mainApp`, with approval and failure guidance, and a Restart Dock Mini action in Settings for permissions that only take effect after relaunch.
- Show the app icon under the pointer while a dragged window is over the Dock panel; the window is no longer moved during the drag and returns to its original position on drop.
- Show a manual System Settings route when a privacy pane cannot be opened, and a Settings hint when a permission request produces no visible prompt.
- Show a live insertion indicator while dragging a window over the Dock panel, reveal the panel on entry, and pin the window at the indicated position on drop.
- Animate the window's return to its original position after pinning, and animate pinned items out of the Dock panel when they are removed or dragged out.
- Fix pinned windows shifting vertically after being dropped into Dock Mini by restoring their original position in the Accessibility coordinate space.
- Increase the default Settings window height from 680 to 760 points.
- Bring Dock Mini forward before every system permission prompt and poll permission status every 250 ms for up to 60 seconds after a request, so grants appear sooner.
- Restore the Settings window as frontmost after closing System Settings, and make Settings resizable with native macOS scrolling behavior.
- Default the global pin shortcut to `⌃⌘P`, allow recording a custom key combination or disabling it, and show `⚠️` when macOS reports the shortcut is already registered.
- Use native menu highlight tracking for pinned rows, add Traditional Chinese and Korean, and allow manual preview-panel height.
- Restore a successfully dropped window to its original position before showing its pinned icon; preserve pinning if Accessibility refuses restoration and document that macOS owns the native drag and Split View behavior.
- Use an emoji close control for removing pinned windows in the menu-bar list.
- Restore the Dock Mini Settings window after returning from System Settings, make permission retry actions refresh status first, and show a warning marker while any permission is missing.
- Keep windows pinned when snapshot capture fails, retry capture on preview requests, refresh Input Monitoring status after System Settings authorization, and highlight menu rows on hover.
- Resolve the active app window by unique AX/CG bounds before requiring a title match, supporting apps such as Sublime Text whose AX title can differ from CGWindow metadata.
- Insert newly pinned external windows at the drop position, including before the first item and between existing items.
- Add a configurable preview-panel width and adapt panel height to the captured window's aspect ratio while respecting display bounds.
- Separate non-prompting permission status checks from explicit authorization requests; add bounded status refresh and macOS-compatible System Settings URL fallbacks.
- Unify pinned-item dragging so crossing another item reorders it and releasing outside the panel removes it, avoiding competing drag/drop recognizers.
- Prevent an empty Settings window at launch and avoid duplicate SwiftUI status items.
- Suppress the SwiftUI Settings scene's launch presentation, host the actual settings view, and route privacy settings through the current Privacy & Security extension.
- Clarify Input Monitoring process authorization versus list membership, retain its Settings route when authorized, show the active app bundle path, and refresh/retry monitoring on focus return.
- Add a test runner that selects an installed Xcode toolchain when the active Command Line Tools SDK lacks XCTest.
- Prevent Dock Mini panel-originating drags from being reported as failed window pins; route blank-area drags to panel movement.
- Put pinned-window activation and an inline red close-icon removal control in one native menu row; remove the trash icon.
- Allow clicking a displayed pinned-window preview to activate that exact window through the existing validated activation service.
- Route resize hit zones explicitly through the panel hosting view so mouse-down reaches the resize handler; capture resize gestures through mouse-up even as the panel moves; center pinned app icons; hide authorized permission actions.
- Initialize Git conventions for ignored build output, normalized text files, and identifiable, changelog-backed Codex commits.
