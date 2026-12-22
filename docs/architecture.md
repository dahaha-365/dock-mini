# Architecture

## Process lifecycle

The app delegate acquires a nonblocking process-wide advisory lock during `applicationWillFinishLaunching`, before Dock Mini starts its panel or monitoring resources. The lock file lives in the current user's temporary directory and may remain after exit; kernel lock ownership, not file existence, determines whether another instance is running. The kernel releases the lock automatically when the owning process exits or crashes. Lock acquisition errors fail closed so the app cannot accidentally start without single-instance protection.

## Layers

- **App**: process lifecycle, dependency composition and menu-bar entry.
- **Core/Models**: serializable configuration and pinned-window metadata.
- **Core/Protocols**: interfaces for privileged OS services.
- **Features**: Dock, Preview, Settings and MenuBar presentation/coordinators.
- **Services**: AppKit, Accessibility, CoreGraphics, ScreenCaptureKit and persistence adapters.
- **Tests**: pure model tests and opt-in real-system integration tests.

## Runtime identity versus persisted identity

`CGWindowID` and `AXUIElement` are runtime handles. They are not durable identifiers and must not be trusted after process restart or window recreation. Pinned entries are session-only by default. If the user opts into local persistence, persist only a versioned DTO containing item UUID, bundle identifier, display label and creation date. Never persist PID, CGWindowID, AX references, title, bounds or capture frames.

At runtime, bind an active pinned item to a validated tuple such as:
- process identifier;
- bundle identifier;
- current CGWindowID;
- AX window element;
- last observed title and bounds.

Revalidate before preview and activation. Restored entries begin in `needsReattachment`; the user chooses among the windows the matching app exposes as Accessibility standard windows, including a Stage Manager strip thumbnail paired with its real window. A CoreGraphics-only background or stale window that the app cannot address is never offered, and an app reporting no standard window offers no choice. Revalidate the selected runtime tuple immediately before binding, reject duplicates, and never auto-select based on title. If identity is ambiguous, keep the saved entry unresolved. See `docs/adr/049-reattachment-standard-windows-and-stage-manager.md`.

Pinned titles, bounds and availability are refreshed on demand rather than on a timer. The dock panel refreshes when it is revealed and the menu bar refreshes when the menu opens; while a visible panel stays open a ten-second cadence keeps titles current and stops when the panel hides. App activation, launch and Space changes only mark the content as stale, and a terminated app is handled immediately because the entry loses its runtime identity. One refresh pass enumerates the window list once and matches every pinned window against that shared snapshot; Accessibility title lookups run off the main actor and are only requested for entries whose title CoreGraphics hides. See `docs/adr/029-on-demand-pinned-content-refresh.md`.

`DockStore` owns opt-in persistence, schema versioning, safe-field migration from legacy state, and clear/disable behavior. UI orchestration keeps restored items non-actionable until explicit reattachment. Diagnostics are assembled as a bounded local report (OS/app version and counts only) and copied only after explicit consent.

## Window discovery

Use `CGWindowListCopyWindowInfo` for candidate metadata. Filter out Dock Mini itself, desktop elements, non-window layers and unusable candidates. Use Accessibility to inspect actual app windows and establish a stronger relation to the target window.

Enumeration is expensive, so a pass takes one snapshot of the session's windows and matches every pinned window against it, instead of enumerating once per pinned window. Cache the app bundle identifier per process while building candidates so one enumeration performs one running-application lookup per process rather than one per window. Resolve app icons through a cache keyed by bundle identifier so rendering the panel does not decode an icon per item on every content change. Accessibility application elements are cached per process as well: creating an element registers client-side state that the system does not release, so a fresh element per query slowly grows the process. See `docs/adr/031-bounded-session-memory.md`.

Window enumeration alone is not sufficient to reliably determine which window the user is dragging. The drag monitor needs a tested correlation strategy between mouse-down origin, window bounds, pointer movement and mouse-up target.

## Window activation

Activating an `NSRunningApplication` activates a process, not necessarily the exact pinned window. The production implementation must resolve the corresponding AX window and use supported AX actions/attributes to raise and focus it, handling errors and unsupported apps.

Activation matches the pinned window against the full session window list, so a window that exists but is not on screen, such as an inactive tab of a tabbed application, is recognised as existing. A window that exists but cannot be raised is reported separately from a window that is gone, and only the latter marks the pinned item unavailable. See `docs/adr/032-activate-windows-that-exist.md`.

## Window preview

Use ScreenCaptureKit to resolve a current `SCWindow` and capture with a desktop-independent window filter. Start capture only while a preview is visible. Stop streams on pointer exit, window close, permission loss and app termination. Coalesce output through a one-frame latest-value buffer before delivering it to the main thread, so a slow UI cannot accumulate stale `CGImage` frames. Keep pin-time images in a 12 MiB LRU cache and recapture an evicted image only when its preview is next requested.

Dock reveal state must track pointer presence independently for the dock panel and preview panel. Entering the preview cancels a pending dock hide; leaving the preview schedules hide only when the pointer is also outside the dock. Keep preview-capture grace-period ownership separate from dock auto-hide state.

## Dock panel

Use a borderless, non-activating `NSPanel` hosted with SwiftUI. Select the display from the pointer/drop point, convert CoreGraphics event coordinates using that display's bounds, and recalculate geometry when the screen configuration changes. Place the preview on the same display. Test window level and collection behavior across Spaces and full-screen apps; document any OS limitations.

The panel can be moved by blank material after a 0.15-second hold; an AppKit tracking loop continues movement through mouse-up, then it snaps to the nearest left/right/bottom edge and stores a normalized edge offset in dock configuration. During movement, update the frame without requesting a redraw of unchanged content; redraw remains enabled for layout changes and snap animation. Exclude pinned item content and resize handles from movement. The global window-pin listener ignores gestures that start within the panel bounds to avoid treating panel repositioning as an external window drag. After system-driven screen changes or window repositioning, restore the panel from the saved normalized position without persisting the OS-adjusted frame; only a Dock Mini drag updates the saved position. When snapping a panel whose length auto-expanded to fit pinned items, normalize using that actual rendered length. Edge resize handles adjust length/thickness. Programmatic frame changes must not be mistaken for user movement. A hidden panel retains its full frame outside the display and must not be clipped to the visible screen rect, or its SwiftUI content will be compressed and cannot reveal correctly. Use a clear panel background and a continuous rounded surface: Liquid Glass from macOS 26 and the system material before that, both with the same corner radius; avoid shadow layers that produce dark borders. See `docs/adr/047-liquid-glass-surfaces.md`. Reordering changes the in-memory/persisted pin order only.

Preview mode is either an on-demand live ScreenCaptureKit stream, a single ScreenCaptureKit still captured on pin and held only in memory, or disabled. Pin-time still capture is the default for new and legacy configurations with no saved preview mode; explicit existing mode choices remain unchanged. With previews disabled, hovering a pinned item starts no capture and shows no preview panel, while clicking the item still activates its window; switching to that mode closes an open preview, stops its capture session and clears the retained stills. A still capture resolves its target from the full shareable content, so a window that is not on screen, such as an inactive tab of a tabbed application, can still be previewed; a live stream keeps the on-screen subset because an off-screen window produces no frames; such a window falls back to a still of its last content, shown with a note that the window is not on screen. See `docs/adr/046-live-preview-falls-back-to-a-still.md`. Under Stage Manager a window in the strip keeps its identity but is reported at the thumbnail's frame, and ScreenCaptureKit returns the skewed thumbnail; such a presentation is recognised against the window's Accessibility frame and refused as not on screen, and a live preview without an image shows the last frame the session captured for that window, with the same note. A window parked in another stage reports not on screen; see `docs/adr/048-preview-under-stage-manager.md`. See `docs/adr/033-preview-off-screen-windows.md`. The still is discarded when the item is removed, mode changes, or the app terminates. The preview header always shows the app name and window title, independent of the dock-item title visibility preference. Clip preview panel hosting/material layers to continuous rounded corners and disable native window shadows to avoid dark outlines. App icons are resolved from the app bundle at render time and are not persisted.

Both panels publish their content through observable models instead of replacing the hosting view's root view, so an update diffs the existing tree rather than rebuilding it; the preview panel keeps its instance between hovers. The dock item hover state is applied after the pointer settles so that sweeping across the panel does not rebuild the item list for every item it passes.

A dragged dock item is carried by a separate floating proxy panel that follows the pointer, because a window clips its content to its own frame and the item would otherwise disappear at the panel edge. The dragged item keeps its slot in the panel while the proxy carries it, which also makes the insertion target deterministic. See `docs/adr/035-dragged-item-outside-panel.md`.

The dock panel carries no notice text. The panel content holds only the items, their titles and the brand mark; notices are presented by the toast presenter, which renders a level symbol and tint, so the shelf keeps a stable layout. From macOS 26 the toast surface is Liquid Glass and the glass carries the level tint; earlier systems keep a visual effect view. See `docs/adr/034-notices-as-toasts.md` and `docs/adr/047-liquid-glass-surfaces.md`.

At app launch, preflight Input Monitoring and Accessibility with non-prompting checks and start pin monitoring only when both are already authorized. Do not request permissions during startup: users explicitly invoke `CGRequestListenEventAccess()`, `AXIsProcessTrustedWithOptions` with its prompt option, or `CGRequestScreenCaptureAccess()` from Settings. These public APIs may prompt, but macOS controls prompt presentation and may not repeat one after a prior decision. Keep Open Settings separate from Request. Route pane links through version-aware `NSWorkspace` URLs with fallback to the legacy security pane and then the System Settings root. Poll non-prompting preflight checks briefly after requests and refresh when the app or Settings becomes active; retry pin monitoring when required permissions become available, without issuing another request.

## Pinned-window lifecycle

Workspace notifications trigger revalidation of active pinned identities. Process termination marks a pin explicitly closed; active Space/display changes may mark a still-running window unavailable but must not silently delete or replace it. Availability is in-memory state and not part of serialized pin data. Reopening an app does not restore an old CGWindowID: the entry follows the window the application shows again when that window is unambiguous, and the user chooses a window when several remain. See `docs/adr/037-automatic-rebinding-after-app-restart.md`.

## Concurrency

- UI state and AppKit window operations are main-actor isolated.
- Capture and discovery operations should not block the main thread.
- Use explicit ownership for event taps, notification observers, AX observers and SCStreams.
- Every started resource must have a deterministic stop path.
