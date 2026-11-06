# ADR-014: Single instance and default pin-time snapshots

- Status: Accepted
- Date: 2026-11-06

## Context

Multiple Dock Mini processes would create competing menu-bar items, panels, event taps and window observers. Pin-time still capture is supported and avoids a continuous capture stream after pinning.

## Decision

Acquire a nonblocking advisory file lock in `applicationWillFinishLaunching`, before Dock Mini starts its panel or monitoring resources. A duplicate process or a lock acquisition error exits without initializing the app. Keep the lock file in the temporary directory, write the owner PID for diagnostics, and use kernel lock ownership—not the PID or file existence—to determine whether another instance is running. The kernel releases the lock automatically on process exit. Set pin-time screenshot mode as the default in the configuration initializer and decoder. Keep live preview selectable. Persisted explicit preview settings are not migrated or overwritten.

## Alternatives

- Detect duplicate processes by scanning process names: rejected because it is race-prone and can confuse unrelated or stale processes.
- Delete the lock file on exit: unnecessary because advisory lock ownership is kernel-managed; file existence alone is not considered a lock.
- Force all existing users into screenshot mode: rejected because it would override explicit saved preferences.

## Consequences

The lock is local to this machine and is independent of TCC permission identity. A stale lock file does not block future launches. Lock failure intentionally prevents running without single-instance protection. Pin-time screenshots require ScreenCaptureKit support/authorization (macOS 14+ for `SCScreenshotManager`) and remain in memory only; macOS 13 users may need to select live preview.
