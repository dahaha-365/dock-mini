# ADR-004: Resolve and raise the exact pinned window

- Status: Accepted
- Date: 2026-11-04

## Context

Activating an owning process does not guarantee that the pinned window becomes frontmost. Runtime window IDs and process handles cannot survive restarts and can become stale during a session.

## Decision

Keep the CGWindowID, PID, bundle identifier and last observed bounds only in the in-memory pinned item. Before activation, enumerate current on-screen window metadata, require a unique match for that runtime identity, inspect the owning app's AX windows and uniquely correlate the AX window using PID and bounds, using title to disambiguate multiple same-bounds windows or as a fallback when bounds differ. Activate the owning app without asking it to activate all of its windows, then invoke the supported AXRaise action. Fail closed with an unavailable message when checks or AX actions fail. Use the same unique-bounds-first rule when resolving the focused window for Add Active Window; accessibility titles are not guaranteed to match CGWindow names across applications.

## Alternatives

- Activating `NSRunningApplication` alone only activates the process and may select a different window.
- Persisting CGWindowID or AXUIElement would mistake ephemeral handles for durable identity.
- Clicking at window coordinates or using undocumented APIs is imprecise and unsupported.

## Consequences

Accessibility authorization remains required. AX window lists, attributes or AXRaise may be unavailable for protected or non-cooperating apps; minimized and off-screen windows may not appear in on-screen CG metadata. Users may need to repin after a window is recreated. If multiple windows overlap with indistinguishable bounds and the AX title cannot disambiguate them, resolution still fails closed. Unit tests cover tuple matching; exact cross-process behavior requires manual testing on physical macOS.
