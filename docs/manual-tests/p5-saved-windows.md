# P5 manual test: saved windows and reattachment

Run on a physical Apple Silicon Mac with the packaged Dock Mini app. Do not reset or bypass privacy permissions. Use non-sensitive test windows and do not record window titles or content.

## Opt-in, restart and reattachment

1. On a clean preference domain, launch Dock Mini and verify “Restore saved window entries on launch” is off and no pin metadata is written.
2. Pin two distinct windows from one app, enable saved entries, and quit Dock Mini normally. Relaunch and verify both entries appear unresolved; neither activates nor previews before reattachment.
3. Choose a window for each saved entry. Verify the app presents the current windows for that app and requires explicit selection. Select distinct windows and confirm each becomes available and actionable.
4. Relaunch again with multiple candidate windows. Verify there is no automatic title-based match. Cancel selection and verify the entry remains unresolved.
5. Try choosing a window already assigned to another saved entry. Verify duplicate assignment is rejected. Close a selected window before confirming selection if feasible; stale candidates must be rejected.

## Migration, clearing and diagnostics

1. Seed a legacy `dockMini.pinnedWindows` preference using test data that includes a title. Enable saved entries and verify safe metadata migrates while the title is omitted and the legacy key is removed.
2. Disable saved entries and relaunch. Verify saved items and persisted metadata are cleared.
3. Enable saved entries again, add entries, select “Clear Saved Windows,” then cancel; verify nothing changes. Confirm the action and verify current and saved items are removed.
4. Select “Copy Diagnostics…” and cancel; verify the clipboard is unchanged. Confirm copying and inspect the report: it may include OS/app versions and item-state counts only, never titles, bundle IDs, screenshots or window content.

Record OS version, app version, signing identity and pass/fail only. Do not attach preference dumps or screenshots containing window metadata/content.
