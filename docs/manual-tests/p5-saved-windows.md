# P5 manual test: saved windows and reattachment

Run on a physical Apple Silicon Mac with the packaged Dock Mini app. Do not reset or bypass privacy permissions. Use non-sensitive test windows and do not record window titles or content.

## Opt-in, restart and reattachment

1. On a clean preference domain, launch Dock Mini and verify “Restore saved window entries on launch” is off and no pin metadata is written.
2. Pin two distinct windows from one app, enable saved entries, and quit Dock Mini normally. Relaunch and verify both entries appear unresolved; neither activates nor previews before reattachment.
3. Choose a window for each saved entry. Verify the app presents the current windows for that app and requires explicit selection. Select distinct windows and confirm each becomes available and actionable.
4. Relaunch again with multiple candidate windows. Verify there is no automatic match when several windows carry the same title, and that the entry stays unresolved until a window is chosen. Cancel selection and verify the entry remains unresolved.
5. Try choosing a window already assigned to another saved entry. Verify duplicate assignment is rejected. Close a selected window before confirming selection if feasible; stale candidates must be rejected.
6. With three open Finder windows, restore an unresolved Finder entry. Verify all three windows appear as separate choices, including when two share the same size or bounds; select each and confirm the chosen window is explicitly revalidated before binding.
7. Repeat with an app that has one standard window plus background/helper windows. Confirm only Accessibility standard windows are offered and the other windows are excluded, and that the single eligible window can reattach without an unnecessary chooser. With an app that reports no standard window (for example Activity Monitor with its window closed and only stale CoreGraphics surfaces left), confirm the chooser offers no window instead of those surfaces.
8. Pin one of an app's windows, then restore an unresolved entry for the same app. Verify the already-pinned window does not appear in the choice list, and that dragging it to the dock again reports it as already pinned.
9. With Stage Manager on, place an app with one window in the strip (off the active stage) and restore its unresolved entry. Confirm the strip thumbnail is paired with the Accessibility standard window, reattaches automatically when it is the only eligible window (or is the only choice in the chooser), and clicking the entry brings the real window to the foreground; preview keeps the behavior from `p3-window-preview.md` item 14.

## Migration, clearing and diagnostics

1. Seed a legacy `dockMini.pinnedWindows` preference using test data that includes a title. Enable saved entries and verify safe metadata migrates while the title is omitted and the legacy key is removed.
2. Disable saved entries and relaunch. Verify saved items and persisted metadata are cleared.
3. Enable saved entries again, add entries, select “Clear Saved Windows,” then cancel; verify nothing changes. Confirm the action and verify current and saved items are removed.
4. Select “Copy Diagnostics…” and cancel; verify the clipboard is unchanged. Confirm copying and inspect the report: it may include OS/app versions and item-state counts only, never titles, bundle IDs, screenshots or window content.

Record OS version, app version, signing identity and pass/fail only. Do not attach preference dumps or screenshots containing window metadata/content.
