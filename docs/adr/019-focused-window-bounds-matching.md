# ADR-019: Resolve focused windows by unique bounds before title

- Status: Accepted
- Date: 2026-11-09

## Context

The Add Active Window action reads an application's focused Accessibility window, then correlates it with on-screen Core Graphics metadata. Some apps, including Sublime Text configurations, can report different AX and CGWindow title strings for the same window. Requiring both bounds and title to match can incorrectly report that no active app window is available, even when the window geometry uniquely identifies it.

## Decision

When correlating a window from Accessibility to Core Graphics metadata within the same process, first accept a unique bounds match regardless of title. If several windows share matching bounds, use a non-empty exact title match to disambiguate; if no bounds match exists, allow a unique title match as the fallback. Never select arbitrarily when the candidate remains ambiguous. Apply this shared resolver to focused-window lookup and retain the existing runtime `(PID, bundle ID, window ID)` revalidation before pinning.

## Alternatives

- Require exact title and bounds: rejected because title representation varies between APIs and applications.
- Select the first window from the app: rejected because it can pin the wrong specific window instance.
- Relax all matching checks: rejected because overlapping same-process windows must remain unambiguous.

## Consequences

Single-window and uniquely positioned multi-window apps can be pinned even when title strings differ. Overlapping windows with indistinguishable bounds still require a matching AX title and otherwise fail closed. Physical macOS testing is required for Sublime Text and other non-cooperating apps.
