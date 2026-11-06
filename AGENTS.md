# Agent Operating Guide — Dock Mini

This file is normative. If another instruction conflicts with it, preserve user requirements and explain the conflict before proceeding.

## 1. Start every task

1. Read `README.md`.
2. Read `docs/product-requirements.md`, `docs/architecture.md`, and `docs/implementation-status.md`.
3. Read the relevant ADRs and permission requirements.
4. Inspect the existing implementation before editing. Do not replace working code with a fresh simplified version.
5. If a task depends on current Apple API behavior, consult current Apple Developer Documentation and record the API availability and limitations.

## 2. Product invariants

- Product name and displayed name: **Dock Mini**.
- Native macOS application; Swift + SwiftUI + AppKit.
- Apple Silicon only. Do not add `x86_64` to build architectures or universal-binary packaging.
- Minimum deployment target starts at macOS 13.0. Raise it only with an explicit rationale.
- The pinned object is a particular window instance, not an application shortcut.
- Multiple windows from one app are separate dock items.
- A window ID is runtime-only and must never be treated as a durable identity.
- Window previews are on-demand and must stop when no longer needed.
- Do not persist window screenshots or send window content over the network.
- Use native system UI and respect the current macOS appearance. Avoid custom imitation of standard macOS controls.
- Keep privileged macOS APIs behind protocols/services so they can be tested and replaced.

## 3. Required workflow

Use this sequence for non-trivial work:

### Planning
- State the user-visible behavior being changed.
- Identify affected modules, permission implications, API availability, and failure modes.
- Define acceptance tests before implementation.

### Design
- Keep UI, orchestration, persistence, and OS integration separate.
- Prefer the smallest native API surface that meets the requirement.
- Record significant decisions in `docs/adr/` using `docs/adr/000-template.md`.

### Coding
- Make focused changes.
- Use Swift concurrency correctly; UI mutations belong on `MainActor`.
- Avoid force unwraps and silent permission failures.
- Every observer, event tap, stream, and capture session must have explicit start/stop ownership.
- Do not add third-party dependencies without explaining why a system framework is insufficient.
- Do not invent APIs. Check SDK declarations and deployment availability.

### Testing
- Run `swift test` and `swift build` when available.
- Add unit tests for pure logic and state transitions.
- Privileged integration tests must be opt-in and documented; never make CI depend on a user's Accessibility permission.
- Test on real Apple Silicon macOS for cross-process window behavior. Simulator results are not sufficient.

### Documentation
- Update `docs/implementation-status.md` when a capability changes status.
- Update product/permission docs when behavior or access requirements change.
- Add screenshots only when they are genuine captures of the current app.
- Keep README claims aligned with verified implementation.

## 4. macOS API rules

- `CGWindowListCopyWindowInfo` provides window metadata, not a complete reliable drag-and-drop contract.
- Accessibility APIs may fail for protected, sandboxed, elevated, or non-cooperating apps. Check trust and AX errors.
- Global event taps can be disabled by the system and require appropriate user authorization. Handle timeout/disabled events and provide a recovery path.
- `CGWindowID` is ephemeral. Revalidate PID, bundle ID, AX window reference, and current window list before acting.
- `SCWindow` capture availability and capture permissions are distinct from Accessibility control.
- ScreenCaptureKit does not guarantee capture of every protected/system window.
- Do not claim that `.statusBar` level guarantees visibility over every full-screen, secure, or system surface.
- Spaces and full-screen behavior must be verified empirically; document known limitations.
- Do not use private APIs, undocumented selectors, code injection, Accessibility permission circumvention, or screen-recording permission circumvention.

## 5. Code conventions

- Swift naming conventions; types in UpperCamelCase, members in lowerCamelCase.
- One primary type per file unless a small tightly related helper is clearer.
- Prefer value types for models and `@MainActor` for UI-facing coordinators.
- Use `Sendable` where appropriate; do not silence concurrency diagnostics without justification.
- Use `Logger` rather than `print` for runtime diagnostics.
- Avoid storing `AXUIElement`, `NSRunningApplication`, `SCWindow`, or `CGWindowID` as durable persisted identity.
- User-facing strings should be localizable; keep copy concise and clear.
- Add comments for non-obvious OS behavior, not for obvious syntax.

## 6. Definition of done

A task is done only when:
- behavior matches acceptance criteria;
- failure and permission-denied states are handled;
- tests/build pass or failures are clearly reported;
- docs and implementation status are updated;
- no unsupported capability is described as complete;
- no unrelated files or generated build artifacts are committed.
