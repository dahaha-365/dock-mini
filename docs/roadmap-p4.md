# P4 Implementation: Window Interaction Reliability

P4 source implementation makes pin/drop feedback, display selection and stale-window lifecycle behavior more explicit. Split View can claim a title-bar drag for its own edge-tile interaction; Dock Mini must not suppress or circumvent that system behavior. Source tests/build do not substitute for the physical-device acceptance matrix.

## P4.1 Drag reliability and diagnostics

- Preserve event order from mouse-down through mouse-up without doing slow Accessibility work inside the event-tap callback.
- Keep hit testing restricted to visible windows at drag origin, but validate the runtime PID/bundle/window tuple against the full current session window list at drop. Never pin a replacement window based on matching title alone.
- Track a bounded rejection reason (no eligible origin, below-threshold movement, outside Dock, duplicate, stale identity, event tap unavailable) for development diagnostics. Do not record window titles or content.
- Verify ordinary pin drops separately from macOS Split View edge gestures. Clearly explain when the system owns the drag rather than showing a misleading successful Dock reveal as a pin attempt.

## P4.2 Spaces and display topology

- Select the display associated with the pointer/drop target rather than relying on `NSScreen.main` (implemented).
- Reposition the panel when displays are attached, removed, rearranged or change resolution; handle missing screens without crashing (implemented; manual validation pending).
- Define and manually verify behavior when a pinned window moves between Spaces, enters/exits full screen, or is temporarily absent from the on-screen list. Revalidate ephemeral IDs before every action.
- Document limitations that macOS does not expose as a reliable public drag/drop contract.

## P4.3 Window lifecycle

- Observe process termination and refresh window identity after workspace/Space changes; remove a pin only when its owning process is confirmed gone, not just hidden on another Space (implemented as recoverable availability states).
- Make stale-window state recoverable and offer explicit removal/retry or repinning (implemented).
- Give each observer a clear owner and deterministic start/stop path; unit-test lifecycle state transitions without requiring TCC permissions.

## Acceptance gate

- `swift test` and `swift build` pass on the configured macOS SDK toolchain. Minimum supported SDK and physical acceptance remain release checks.
- Physical Apple Silicon test matrix covers ordinary drag, Split View edge tiling, Space changes, full-screen transitions, one/multiple displays, display unplug/rearrange and denied/revoked permissions.
- No system drag is swallowed, no ambiguous or replacement window is pinned, no runtime ID is persisted, and pin failures provide actionable status.
- Do not mark Spaces, Split View or multi-display support complete until the physical-device matrix passes.

## P3 prerequisite

P3 implements on-demand ScreenCaptureKit previews, unique `(windowID, PID)` target resolution, single-stream ownership, stale-frame fencing, transient image handling and a hover-exit stop path. Complete the manual P3 permission/capture checks as part of the P4 physical acceptance gate. Fix only verified gaps in permission messaging or lifecycle cleanup; do not treat successful builds as proof of cross-process capture. Persisting a user's pin list remains separate scope and needs an identity/recovery design; never persist CGWindowID, PID handles or screenshots.

## Suggested delivery order

1. Complete `docs/manual-tests/p4-window-reliability.md` and the P3 physical-device acceptance gate.
2. Fix only observed issues in display topology, event ordering, lifecycle observers or P3 preview ownership.
3. P5 source implementation is in place; complete the physical acceptance gates below without recording sensitive titles or screenshots.

## P5 implementation: opt-in saved window entries

**Source implemented; physical-device verification pending.** The implementation keeps persistence disabled by default and stores only UUID, bundle identifier, display label and creation date in a versioned local state. Relaunched entries bind automatically only when their application has exactly one eligible window, otherwise they require user-assisted selection; both paths use runtime revalidation, and title-based matching is not used. Legacy records are migrated without titles. Settings provides disable/clear controls and consent-gated diagnostics containing OS/app versions and state counts only. No runtime IDs, process handles, AX elements, bounds or capture frames are persisted. See `docs/adr/008-opt-in-saved-window-entries.md` and `docs/manual-tests/p5-saved-windows.md`.

### P5 acceptance gate

- `swift test`, `swift build` and app packaging pass on the supported Xcode/macOS toolchain.
- On physical Apple Silicon, verify disable-by-default, opt-in persistence across app relaunch, unresolved state, explicit reattachment, duplicate/stale rejection, migration, clear/disable behavior and diagnostics consent/content.
- Do not call P5 fully accepted until real restart and cross-process reattachment have passed; CI does not depend on user permissions.

## P6 proposal: release hardening and end-to-end acceptance

P6 should close the remaining gap between source-level coverage and trustworthy user-facing behavior before expanding features:

1. **Physical acceptance matrix:** Run the P2/P3/P4/P5 manual suites on Apple Silicon across supported macOS versions, stable signing identity, one/multiple displays, Split View, Spaces/full-screen, permission grant/revoke, restart, migration and app quit. Record only OS/app version, scenario and pass/fail; never collect titles or window content.
2. **Permission and recovery UX:** Verify the packaged app identity in every permission flow, clearly distinguish Input Monitoring, Accessibility and Screen Recording use, and validate retry/revocation behavior without claiming causes the APIs cannot establish.
3. **State and privacy audit:** Test malformed/unknown persisted schema handling, clear/disable semantics, duplicate reattachment and process/window changes. Verify no persisted IDs, titles, bounds or screenshots and no sensitive diagnostic logs.
4. **Release quality:** Confirm arm64-only packaging, stable bundle/signing identity, notarization/install/upgrade behavior, startup/shutdown resource ownership, and accessible/localized essential status and error labels.
5. **Acceptance reporting:** Update implementation status only for scenarios actually verified; document macOS-specific limitations and keep unverified Space/full-screen or protected-window behavior explicitly partial.

Avoid adding new window-matching heuristics or background capture in P6. Any such change needs a separate privacy and identity decision, and must preserve explicit user selection rather than silently choosing a replacement window.
