# ADR-032: Keep a pinned window available while its app cannot raise it

- Status: Accepted
- Date: 2026-11-18

## Context

A Terminal window with several tabs was pinned. Terminal implements every tab as its own window in
the window server, so the pinned tab is a separate window entry that is marked as not on screen
while another tab is active.

Measured on macOS 27:

- The inactive tab is still listed by `CGWindowListCopyWindowInfo`, with the same window number,
  the same bounds and an alpha of 1. Only the `kCGWindowIsOnscreen` key is missing from its row.
- Accessibility exposes one window per Terminal window, not per tab, so the inactive tab has no
  addressable Accessibility window.
- Selecting a tab through Accessibility does not work: `AXPress` on the tab radio button has no
  effect and writing `AXSelected` returns "unsupported". Terminal tabs cannot be switched from
  outside the application.

The activation path looked for the pinned window in the on-screen window list only. The inactive tab
was not in that list, so the activation failed with "window no longer available". The failure was
then treated as a missing window and the pinned item was marked unavailable, which left the dock
panel showing an unavailable item until the user switched back to the pinned tab.

## Decision

- Activation matches the pinned window against the full session window list, not only the visible
  one. A window that exists but is not on screen, such as an inactive tab, is recognised as
  existing.
- A failure to raise a window that still exists is a separate outcome
  (`windowNotActivatable`) from a window that is gone. Only the latter marks the pinned item
  unavailable.
- When the window exists but cannot be raised, the owning application is brought to the front and
  the panel reports the limitation with a recoverable message. The pinned item stays available.
- The Accessibility application element is reused for the activation, like everywhere else.

## Alternatives

- Keep the on-screen window list and accept that a window on another Space or in an inactive tab
  cannot be activated. This is what produced the report.
- Mark the item unavailable but keep the title. The state would still be wrong: the window exists.
- Switch the tab through Accessibility. Terminal does not support it, and other applications differ
  in how they expose tabs, so this would only work for some applications and would rely on
  matching titles heuristically.

## Consequences

A pinned window of a tabbed application keeps its state when the user works in another tab. Clicking
it brings the application to the front and explains that the window itself cannot be raised, which
matches what the platform allows.

The exact window is still the target of an activation whenever the application exposes it. The
change only affects windows that exist but cannot be addressed.

Applications that do not expose their windows to Accessibility are unaffected: their activation
still fails and is reported as before.
