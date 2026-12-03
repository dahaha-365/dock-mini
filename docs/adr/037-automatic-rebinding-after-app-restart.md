# ADR-037: Bind an entry to the window of a restarted application

- Status: Accepted
- Date: 2026-11-24

## Context

A pinned entry refers to a window instance, not to an application. When the user quits an
application and starts it again, the window is a new one: the CoreGraphics window ID and the
process of the pinned window are gone, and the entry cannot be matched by its runtime identity any
more.

The entry became a saved entry for its application at that moment, and the user had to choose a
window for it again. For the common case of an application that shows exactly one window, that is
needless work: the window the application shows again is the window the entry belongs to.

The candidate set makes this harder than it looks. Electron applications such as Cherry Studio own
more than one real window: the visible window and a hidden window of the same size class that the
application keeps in the background. Measured on an Apple Silicon Mac with Cherry Studio 2.2.3:

- the visible window reports the title "Cherry Studio" and the frame `0,31,1920,1049`;
- the hidden window reports the title "Cherry Studio - Tab" and the frame `560,176,800,600`;
- Accessibility reports exactly one standard window, the visible one.

So the number of real windows of the application is not a reliable measure of ambiguity, and the
answer depends on which window the application really shows.

The earlier rule bound an entry only when the application had exactly one eligible window, and it
matched a title only inside the same process. After a restart the process is new, so the title of
the entry could not be used at all, and an application with one visible window plus a hidden
background window stayed unresolved.

## Decision

An entry whose application was restarted follows the window of the application again, as long as
the choice is unambiguous. The rules are ordered from the strongest signal to the weakest one:

1. the window of the application that still carries the title of the entry;
2. the only window of the application that is on screen, while the other windows of the
   application are hidden;
3. the only real window of the application, also when it sits on another Space.

When none of the rules applies, the entry stays unresolved and the user chooses a window for it.
The chooser is the same one that is used for an entry that is restored after a restart of Dock Mini
itself, and it offers the distinct real windows of the application.

The title of an entry is in-memory state. It is kept while the entry waits for a window and it is
not written to the saved entries, which still hold no title and no runtime identity. A title that
several windows carry is ambiguous and never decides the binding.

An application that is still starting shows no window in its first moments. The content stays stale
while such an entry waits for its window, so the binding is retried on the next reveal of the
dock panel or the next opening of the menu bar, instead of waiting for another app switch.

## Alternatives

- Keep the explicit choice for every restart. The user confirms the same window every time an
  application is restarted, which is the work this change removes.
- Match by the frame of the old window. The application restores its window at another size or
  another position, and a frame is not an identity.
- Match by the process of the old window. A restarted application has a new process.
- Bind the entry to the window of the application that is in the foreground. The application may
  show more than one window, and the foreground window is not necessarily the pinned one.
- Remember the window title in the saved entries. The saved entries deliberately hold no title and
  no runtime identity, so that a stored entry cannot point at a window of the system.

## Consequences

An application that is quit and started again is bound to its window again without user input, in
the common case of an application that shows one window. The entry follows the visible window of an
application that keeps hidden background windows, which is the case for Electron applications.

The binding is still a guess in the sense that the application decides which window it shows, but it
is a guess about the application, not about a window of another application: only real windows of
the same application are considered, and a title that several windows share never decides.

An application that shows several windows at the same time still needs the explicit choice, so the
behaviour of those applications is unchanged.

The retry while an application starts costs one window enumeration per reveal of the dock panel,
and only while an entry waits for a window of a running application.
