# ADR-044: Report every global shortcut registration outcome

- Status: Accepted
- Date: 2026-12-04

## Context

The global pin shortcut is registered with `RegisterEventHotKey` using an exclusive option, so
another application that already owns the combination makes the registration fail with
`eventHotKeyExistsErr`. Only that one outcome was reported to the interface. A registration that
failed for any other reason, and an event handler that could not be installed at all, were written to
the log and nothing else: Settings showed the shortcut as usable while pressing it did nothing.

## Decision

- Registration reports one of four states: `registered`, `disabled`, `conflict` or `failed`.
  `GlobalHotKeyRegistrationPolicy` maps the enabled flag and the registration status to that state, so
  the mapping is unit-tested without Carbon.
- A missing event handler is reported as `failed` as well: a registered shortcut whose presses cannot
  be delivered must not look usable.
- Settings shows the warning mark for a conflict and for a failure, each with its own message. The
  failure message is localized in the eight supported languages.

## Alternatives

- Report every failure as a conflict. It tells the user to pick another shortcut when the real problem
  may be different.
- Keep logging only. The user has no way to learn that the shortcut does not work.

## Consequences

- A shortcut that silently does nothing is now visible in Settings.
- While a new shortcut is being recorded the shortcut is unregistered, so the state is `disabled` and
  no warning is shown.
- One new localized key is added; the localization completeness check covers it.
