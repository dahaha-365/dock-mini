# ADR-005: Keep Input Monitoring authorization recoverable and app-scoped

- Status: Accepted
- Date: 2026-11-04

## Context

P2 cannot receive cross-process mouse events without Input Monitoring access. CoreGraphics preflight reports whether access is currently available, but does not explain whether a user has not decided, denied, or authorized a different code identity. Rebuilding an ad-hoc-signed executable can also change its code requirement and cause macOS privacy authorization not to match the new binary.

## Decision

On explicit enable, call `CGRequestListenEventAccess()`. Start monitoring immediately if preflight then reports authorized; otherwise show an actionable missing-access state and link to System Settings. The request may not prompt or automatically add the app to the Input Monitoring list; instruct the user to add the packaged `.app` using the pane's supported UI, not the inner executable or `swift run` process. Open Settings only after explicit user selection or as a recovery route, recheck on app activation and explicit retry. Keep event-tap callbacks minimal and process events in order on the main queue. Sign the packaged bundle with a CodeDirectory identifier matching `CFBundleIdentifier`; allow a stable local/developer signing identity to be provided with `CODE_SIGN_IDENTITY`.

## Alternatives

- Treating a false preflight as a permanent denial is inaccurate and provides no recovery path.
- Opening Settings without checking the request result can make a newly granted permission appear ignored.
- An ad-hoc signature per rebuilt binary does not provide a stable identity for persistent TCC grants.

## Consequences

Local ad-hoc signing keeps distribution simple but may require reauthorization after rebuilds. Persistent development authorization requires the same bundle ID and stable signing identity on each build. Permission is never bypassed; without the grant, pinning remains disabled and its state is explained.
