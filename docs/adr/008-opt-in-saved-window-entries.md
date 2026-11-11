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
