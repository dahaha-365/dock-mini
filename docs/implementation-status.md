# Implementation Status

This file is the source of truth for what is actually implemented.

| Capability | Status | Notes |
|---|---|---|
| Swift package / app entry | Implemented | Native SwiftUI menu-bar app; macOS 13.0+, arm64 release build verified |
| Single-instance enforcement | Implemented; manual verification pending | Nonblocking process-wide advisory file lock acquired before app UI and monitoring setup; duplicate launches and lock errors exit without starting a second instance |
| Basic NSPanel | Implemented | Fixed main-display panel; non-activating, native material; edge reveal and delayed retract implemented |
| Settings model and controls | Implemented | Form controls use bounded in-memory configuration and update panel geometry/behavior |
| P1 edge reveal and auto-hide | Implemented | Panel-local tracking area, reveal-strip frame and cancellable delayed hide; arm64 process builds; manual edge/focus interaction check remains |
| Window metadata enumeration | Partial | Layer/alpha/bounds filtering plus AX PID/bounds/title correlation; protected/non-cooperating apps may be rejected |
| P2 window drag-to-pin | Implemented; manual verification pending | Recoverable Input Monitoring request, bundle-matched app signing, ordered listen-only event tap, surfaced outside-target/no-origin/stale/duplicate outcomes, below-threshold debug reason, AX hit-element resolution or unique same-PID fallback, all-session-window validation; see `docs/manual-tests/p2-window-pinning.md` |
| Exact AX window activation | Implemented; manual verification pending | Revalidates the runtime window tuple and uniquely matches AX bounds/title before AXRaise; unsupported/stale windows show a recoverable panel message |
| ScreenCaptureKit preview (P3) | Implemented; manual verification pending | Pin-time still screenshot is the default; optional exact-window SCStream remains on-demand with hover grace period/stale-frame fencing; captured pixels are transient, still capture requires macOS 14+; unsupported/protected windows may fail. See `docs/manual-tests/p3-window-preview.md` |
| P4 window lifecycle | Implemented; manual verification pending | App launch/termination/activation and active-Space notifications revalidate pins; closed-owner and still-running unavailable states remain recoverable, runtime availability is not persisted; see `docs/manual-tests/p4-window-reliability.md` |
| Pinned windows | Session-only by default; optional local save implemented, manual verification pending | Saved DTO stores only UUID, bundle ID, display label and creation date; relaunch entries require explicit reattachment; no runtime identity or screenshots persisted |
| P5 saved entries | Implemented; manual verification pending | Opt-in, versioned local state, safe legacy migration, explicit unique-candidate reattachment, clear/disable controls and consent-gated bounded diagnostics; see `docs/manual-tests/p5-saved-windows.md` |
| P6 panel movement and edge snapping | Implemented; manual verification pending | Background drag gesture allows blank-material movement; snaps with 24-point clearance from adjacent endpoints; full-size frame is retained when hidden and programmatic moves are excluded; physical mouse check remains |
| Dock reveal while preview is hovered | Implemented; manual verification pending | Reveal state tracks Dock and preview pointer occupancy independently; pending hides cancel on preview entry and resume only after leaving both panels |
| P6 panel resize and appearance | Implemented; manual verification pending | Short ends resize length, expanded exposed-side strips resize thickness, exposed corners resize both via AppKit cursor rects and shared hit testing; opposite edge remains anchored; physical cursor/drag check remains |
| Resize cursor reliability and panel stability | Implemented; manual verification pending | Explicit AppKit cursor rectangles and matching hit zones cover left/right/bottom handles; SwiftUI panel content is not rebuilt during resize; real pointer and resize behavior requires physical mouse verification |
| Interface language | Implemented; manual verification pending | Settings language selector supports Simplified Chinese, US English, French, German, Spanish and Japanese; selection persists in Dock configuration; core interface and actionable dialogs are translated; verify truncation/layout in all locales |
| P6 app icons, titles and ordering | Implemented; manual verification pending | App bundle icons resolved at render time and centered in item cells, title visibility setting, in-panel drag reorder and persistence order sync |
| P6 preview capture mode | Implemented; manual verification pending | One ScreenCaptureKit still captured on pin by default, or optional live stream; still is memory-only and macOS 14+ API gated |
| P6 pin position restoration | Implemented; manual verification pending | Revalidates exact runtime identity and uses Accessibility AX position setting; unsupported/untrusted apps may reject restore with status |
| P6 menu-bar window actions | Implemented; manual verification pending | Native menu style, per-window app icon/title with inline trash-icon remove button, and add the previously active app window; no global hotkey is installed |
| Startup pinning and permission prompt policy | Implemented; manual verification pending | Launch preflights permissions and starts monitoring only when already authorized; Input Monitoring is requested only by explicit user action, with delayed System Settings fallback if still unauthorized |
| Settings permission status and recovery | Implemented; manual verification pending | Shows preflight status and native bordered Request/Open Settings buttons only while each permission is unauthorized; Input Monitoring guidance explains adding the packaged `.app` with System Settings `+` when macOS does not register it automatically; refreshes on Settings appearance/app activation. Screen Recording status does not guarantee capture of an individual window |
| Multi-monitor targeting (P4) | Implemented; manual verification pending | Dock selects display from pointer/drop CG coordinate, converts per-display frames and repositions on topology notifications; preview uses dock display |
| Space/full-screen compatibility | Not verified | P4 marks absent still-running windows recoverably unavailable; actual panel and pin behavior needs physical macOS test matrix |
| Nuxt landing site | Scaffolded | Static generation configuration |
| CI | Scaffolded | macOS build/test and Pages deployment |

Do not change a row to Complete without implementation, tests and documented manual verification.

P3–P6 source implementations are in place, but cross-process capture, permissions, drag restoration, panel interaction, multi-display, Space/full-screen, Split View, persistence across a real app restart and explicit reattachment are not physically verified. The menu action satisfies P6's menu-or-shortcut option; no global shortcut is installed. Complete the P6 manual matrix before marking these capabilities fully accepted.
