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

Revalidate before preview and activation. Restored entries begin in `needsReattachment`; the user chooses among current windows for the matching app. Revalidate the selected runtime tuple immediately before binding, reject duplicates, and never auto-select based on title. If identity is ambiguous, keep the saved entry unresolved.

`DockStore` owns opt-in persistence, schema versioning, safe-field migration from legacy state, and clear/disable behavior. UI orchestration keeps restored items non-actionable until explicit reattachment. Diagnostics are assembled as a bounded local report (OS/app version and counts only) and copied only after explicit consent.

## Window discovery

Use `CGWindowListCopyWindowInfo` for candidate metadata. Filter out Dock Mini itself, desktop elements, non-window layers and unusable candidates. Use Accessibility to inspect actual app windows and establish a stronger relation to the target window.

Window enumeration alone is not sufficient to reliably determine which window the user is dragging. The drag monitor needs a tested correlation strategy between mouse-down origin, window bounds, pointer movement and mouse-up target.

## Window activation

Activating an `NSRunningApplication` activates a process, not necessarily the exact pinned window. The production implementation must resolve the corresponding AX window and use supported AX actions/attributes to raise and focus it, handling errors and unsupported apps.

## Window preview

Use ScreenCaptureKit to resolve a current `SCWindow` and capture with a desktop-independent window filter. Start capture only while a preview is visible. Stop streams on pointer exit, window close, permission loss and app termination. Coalesce output through a one-frame latest-value buffer before delivering it to the main thread, so a slow UI cannot accumulate stale `CGImage` frames. Keep pin-time images in a 32 MiB LRU cache and recapture an evicted image only when its preview is next requested.

Dock reveal state must track pointer presence independently for the dock panel and preview panel. Entering the preview cancels a pending dock hide; leaving the preview schedules hide only when the pointer is also outside the dock. Keep preview-capture grace-period ownership separate from dock auto-hide state.

## Dock panel

Use a borderless, non-activating `NSPanel` hosted with SwiftUI. Select the display from the pointer/drop point, convert CoreGraphics event coordinates using that display's bounds, and recalculate geometry when the screen configuration changes. Place the preview on the same display. Test window level and collection behavior across Spaces and full-screen apps; document any OS limitations.

The panel can be moved by blank material after a 0.15-second hold; an AppKit tracking loop continues movement through mouse-up, then it snaps to the nearest left/right/bottom edge and stores a normalized edge offset in dock configuration. During movement, update the frame without requesting a redraw of unchanged content; redraw remains enabled for layout changes and snap animation. Exclude pinned item content and resize handles from movement. The global window-pin listener ignores gestures that start within the panel bounds to avoid treating panel repositioning as an external window drag. After system-driven screen changes or window repositioning, restore the panel from the saved normalized position without persisting the OS-adjusted frame; only a Dock Mini drag updates the saved position. When snapping a panel whose length auto-expanded to fit pinned items, normalize using that actual rendered length. Edge resize handles adjust length/thickness. Programmatic frame changes must not be mistaken for user movement. A hidden panel retains its full frame outside the display and must not be clipped to the visible screen rect, or its SwiftUI content will be compressed and cannot reveal correctly. Use a clear panel background and a continuous rounded material shape; avoid shadow layers that produce dark borders. Reordering changes the in-memory/persisted pin order only.

Preview mode is either an on-demand live ScreenCaptureKit stream or a single ScreenCaptureKit still captured on pin and held only in memory. Pin-time still capture is the default for new and legacy configurations with no saved preview mode; explicit existing mode choices remain unchanged. The still is discarded when the item is removed, mode changes, or the app terminates. The preview header always shows the app name and window title, independent of the dock-item title visibility preference. Clip preview panel hosting/material layers to continuous rounded corners and disable native window shadows to avoid dark outlines. App icons are resolved from the app bundle at render time and are not persisted.

At app launch, preflight Input Monitoring and Accessibility with non-prompting checks and start pin monitoring only when both are already authorized. Do not request permissions during startup: users explicitly invoke `CGRequestListenEventAccess()`, `AXIsProcessTrustedWithOptions` with its prompt option, or `CGRequestScreenCaptureAccess()` from Settings. These public APIs may prompt, but macOS controls prompt presentation and may not repeat one after a prior decision. Keep Open Settings separate from Request. Route pane links through version-aware `NSWorkspace` URLs with fallback to the legacy security pane and then the System Settings root. Poll non-prompting preflight checks briefly after requests and refresh when the app or Settings becomes active; retry pin monitoring when required permissions become available, without issuing another request.

## Pinned-window lifecycle

Workspace notifications trigger revalidation of active pinned identities. Process termination marks a pin explicitly closed; active Space/display changes may mark a still-running window unavailable but must not silently delete or replace it. Availability is in-memory state and not part of serialized pin data. Reopening an app does not restore an old CGWindowID; with saved entries enabled, the user explicitly reattaches to a current window, otherwise they may need to repin.

## Concurrency

- UI state and AppKit window operations are main-actor isolated.
- Capture and discovery operations should not block the main thread.
- Use explicit ownership for event taps, notification observers, AX observers and SCStreams.
- Every started resource must have a deterministic stop path.
