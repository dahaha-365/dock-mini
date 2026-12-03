# ADR-038: Make the orchestration layer injectable and split coordinator responsibilities

- Status: Accepted
- Date: 2026-12-03

## Context

`AppEnvironment` had grown to roughly 950 lines. It was the single place that created and held every
OS-facing service as a concrete class, owned the dock configuration persistence, the permission
flags and their polling tasks, and the pinned-content refresh throttle, while also carrying the
window reattachment orchestration.

Two problems followed from that shape:

1. The orchestration could not be unit-tested. The six services were referenced by their concrete
   types even though matching protocols already existed, so exercising a lifecycle path such as
   "the owning process terminates" required real Accessibility authorization and a live window
   list. The test suite covered the pure resolver logic but not the code that wires it together.
2. Concerns that change for different reasons were interleaved. The configuration `UserDefaults`
   key and its encode/decode logic were duplicated in three methods, the Accessibility element
   cache was the only global singleton reached through `AXApplicationCache.shared`, and the
   permission polling and refresh throttle each owned several private state fields inside the same
   god object.

## Decision

Composition is separated from behaviour, and the cross-cutting coordinators become their own types.

- The six OS services are held by their protocols (`WindowDiscovering`, `WindowActivating`,
  `WindowDragMonitoring`, `WindowCapturing`, `WindowObserving`, `PermissionManaging`) and supplied
  through a dependency-injection initializer that defaults to the production adapters. The app's
  production composition is unchanged; tests pass deterministic in-memory stubs.
- `ConfigurationStore` owns the configuration key, coding and validation in one type. A corrupt
  value is ignored and logged rather than crashing launch.
- The Accessibility element cache is injected into the discovery and activation services and into
  the environment, defaulting to the shared instance. There is no implicit global reach-through
  left in production code.
- `PermissionCoordinator` owns the three authorization flags as published state, the post-request
  status polling and the prompt hint. The environment keeps the same published-facing surface as
  thin forwarding members, so the SwiftUI settings bindings do not change.
- `PinnedContentRefreshCoordinator` owns the refresh *mechanics* — throttling, coalescing a request
  that arrives during a pass into one follow-up pass, completion delivery and the slow cadence that
  runs only while the panel is revealed. The concrete pass (one shared snapshot, hidden-title
  lookups, automatic reattachment) stays in the environment and is injected as an async closure.
- `WindowListMapper` holds the permission-free CoreGraphics row-to-candidate mapping, separate from
  the privileged Accessibility resolution that remains in `WindowDiscoveryService`.

Reattachment orchestration is deliberately *not* extracted into another coordinator. Its decisions
already live in pure, unit-tested resolvers (`WindowReattachmentResolver`,
`AutomaticReattachmentResolver`, `WindowPinResultResolver`); the remaining code mutates the pinned
entries, writes persistence and presents the window chooser, so moving it would relocate complexity
without making it independently testable.

## Alternatives

- Keep the concrete services and only add more resolver tests. This would leave the wiring itself
  untested, which is where the process-termination and workspace-change regressions would actually
  hide.
- Extract a reattachment coordinator as well. Rejected because the residual logic is state and UI
  bound, not a separable mechanism, and the testable decisions are already isolated.
- Introduce a third-party dependency-injection container. Rejected: a hand-written initializer with
  default production arguments covers the need without adding a dependency.

## Consequences

The orchestration layer is now exercised without any TCC grant or real window list: deterministic
stubs cover the process-termination path (runtime identity cleared, the entry returns to
`needsReattachment`) and the workspace-change path (content marked stale without enumerating
windows). The coordinator and mapper mechanics have their own tests with controllable clocks and
synthetic window rows. The suite grows from 176 to 194 tests with no change to runtime behaviour,
the deployment target, the private-API surface or the on-demand refresh cadence.

Future OS-facing work goes through the protocol boundary, and a new persistence or coordinator
concern has an obvious home instead of another field on the god object.
