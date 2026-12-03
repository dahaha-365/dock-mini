# ADR-008: Opt-in saved window entries

- Status: Accepted
- Date: 2026-11-05

## Context

Runtime window identifiers and Accessibility objects are ephemeral. Restoring a window based on title or app identity alone can silently target the wrong window, while storing titles, bounds or screenshots creates unnecessary privacy exposure.

## Decision

Keep pin persistence off by default. When enabled, store a schema-versioned list of UUID, bundle identifier, display label and creation date only. Restore entries in an unresolved state and require the user to select a current window from that app. Revalidate the selected candidate immediately before binding and reject duplicate runtime tuples. Migrate legacy entries while dropping titles. Provide disable/clear controls and consent-gated diagnostics containing versions and state counts only.

## Alternatives

- Persist CGWindowID, PID, AX element or bounds: rejected because these are runtime-only and may be reused or stale.
- Automatically match by title: rejected because titles can be duplicated, private or changed.
- Restore app shortcuts only: rejected because the product pins specific window instances.
- Keep persistence entirely unsupported: rejected because explicit, user-controlled metadata restoration can be provided without retaining runtime identity.

## Consequences

Saved entries cannot be used until explicitly reattached after launch. Users with multiple windows must choose the correct one each time; unsupported or ambiguous candidates remain unresolved. Physical macOS verification is required for cross-process candidate enumeration and selection UX. Persistence adds no new OS permission.

## Amendment (2026-11-11)

Restored entries bind automatically when their application currently exposes exactly one eligible window that passes the same runtime revalidation as manual selection (current window, unique runtime tuple, no duplicate pin). Titles are still never used for matching. When an application has zero or multiple eligible windows, the entry remains unresolved until the user chooses a window. Automatic binding runs at startup and on workspace activity; it adds no persisted data and no new permission.

## Amendment (2026-11-16)

Use the public Accessibility `kAXWindowsAttribute` list and standard-window subrole, when available, to determine the number of user-facing choices. Map each Accessibility frame to a distinct real-sized CoreGraphics window, preferring close frame matches and then the nearest remaining candidate; preserve separate runtime window IDs when several windows share bounds. If Accessibility is unavailable or provides no standard-window frames, fall back to all real-sized CoreGraphics windows for that app. This avoids offering helper windows when the AX list is useful while retaining Finder windows when AX/CoreGraphics frames do not match exactly. Revalidate the selected runtime tuple immediately before binding.

Apple documents `kAXWindowsAttribute` as an array of an application's accessibility windows (available since macOS 10.2). There is no direct public Mission Control listing API. The AX list is app-provided and can be incomplete or unavailable for protected or non-cooperating apps, so CoreGraphics fallback and physical verification remain necessary.

## Amendment (2026-11-24)

An unresolved entry binds itself again to the window of its application when that window is unambiguous, not only when the application exposes exactly one eligible window. The window that still carries the title of the entry wins, then the only window of the application that is on screen, then the only real window of the application. The title is in-memory state of the entry and is still never persisted; a title that several windows share never decides the binding. See `docs/adr/037-automatic-rebinding-after-app-restart.md`.
