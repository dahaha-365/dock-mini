# ADR-036: Reactivate a pinned window that lost its identity

- Status: Accepted
- Date: 2026-11-19

## Context

Activating a pinned window failed with "the app exposes only its current window" for windows that
had been open for a long time, and the user had to bring the window forward from the system Dock
before Dock Mini could match it again.

Two different causes produce that symptom:

- **The application was in the background.** An application that is not in the foreground exposes
  only some of its windows through Accessibility. The Terminal, for example, reports only its key
  window, and the Activity Monitor reports its window with a title that carries a suffix
  ("Activity Monitor – All Processes") while CoreGraphics reports the plain title. The lookup ran
  before the application was activated, so the window of a background application was often not
  found at all.
- **The application recreated its window.** A window that is recreated gets a new identity. The
  pinned entry still carried the old one, so the entry could neither be matched nor activated, and
  the user had to choose the window again.

The lookup also relied on the CoreGraphics title and the Accessibility title being equal, which
they are not for every application.

## Decision

- The application is brought to the front **before** its windows are looked up, and the lookup is
  repeated a few times while the tree of the application settles. The window of a background
  application is found that way, and the app no longer has to be activated by the user first.
- The Accessibility title may carry a suffix that the CoreGraphics title does not have. When the
  bounds of a window match more than one candidate, the title decides, and a title that contains
  the other one is accepted as well.
- When an application exposes the same window more than once, the standard window is the one that
  is raised.
- An entry whose window lost its identity is bound again to the window of the same application that
  still carries its title, instead of asking the user to choose a window again. The re-binding
  needs an unambiguous title, so it never guesses.
- A saved entry that has to be re-bound prefers the window that still carries its title. Without
  that, an entry could silently point at a different window of the same application.
- The notice tells what happened and what to do: the application only exposes its current window,
  it was brought to the front, and the window has to be selected there.

## Alternatives

- Ask the user to bring the window forward first. That is the workaround the notice used to
  describe, and it does not work for a window the application does not expose at all.
- Store the window identity or the title in the saved entries. The saved entries deliberately hold
  no window identity and no title, so a re-binding cannot rely on them across a restart.
- Use the private window number of the Accessibility API to match a window exactly. It is not part
  of the public API.

## Consequences

A pinned window of an application that was in the background is activated in one step again, and an
entry whose window was recreated stays usable instead of asking for a new choice.

A window that the application does not expose at all, for example a window of the Terminal that is
not its key window, still cannot be raised from the outside: the application reports only its
current window, and no public API reaches the other one. The notice says so and the application is
brought to the front.
