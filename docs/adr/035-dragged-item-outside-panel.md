# ADR-035: Keep a dragged item visible outside the dock panel

- Status: Accepted
- Date: 2026-11-18
- Updated: 2026-11-19

## Context

Dragging a pinned item moved the item inside the panel, so the panel clipped it as soon as the
pointer left the panel bounds: the icon disappeared at the edge and the user lost sight of what was
being dragged. The drag also stopped at the panel edge, so a release outside the panel never removed
the item, and an item whose window needs a new attachment could not be dragged at all, because the
round action on its icon swallowed the press.

A window cannot draw outside its own frame, so keeping the item visible requires a second view.

The drag gesture of a SwiftUI view only receives the events that are dispatched to the window of the
view. When the pointer leaves the panel, the events go somewhere else and the gesture ends without
a release. Three mechanisms were tried:

- A tracking session (`NSWindow.trackEvents`) delivers the events outside the window, but it runs a
  modal nested run loop. While it runs, the app does not answer the accessibility API, so the app
  looked frozen to everything outside it.
- A global event monitor does not see the events that are dispatched to the own app, so it stayed
  silent exactly when the drag mattered.
- A small proxy panel under the pointer lost the events at the panel edge, because the window under
  the pointer changed in the middle of the gesture.

## Decision

- The dragged item is carried by a floating proxy panel that follows the pointer. The proxy is a
  separate borderless panel at the status bar level, so it is not clipped by the dock panel and the
  item stays visible for the whole gesture, inside the panel and outside it.
- The proxy carries the icon and the window title, laid out like the panel item, so the user can
  still tell which window is being dragged.
- While the item is dragged, the proxy covers the whole screen of the pointer. The events of the
  gesture therefore stay with the app, and a **local event monitor** sees every one of them,
  including the ones the panel itself no longer receives. The monitor replaces the tracking
  session: it observes the events without a modal loop, so the app stays responsive.
- The proxy follows the pointer onto the next screen, so a drag across screens keeps working.
- The dragged item keeps no slot in the panel: the other items close the gap immediately, with a
  short animation, while the proxy carries the dragged item.
- The place where the dragged item would land is shown by opening a slot for it: the two
  neighbouring items are pushed apart, and the carried item hovers in the opened slot. A separate
  marker would be hidden by the carried item, which is drawn on top of the panel.
- The slot follows the pointer from one gap to the next, and the items slide into their new place
  when the item is released.
- The list is reordered **once**, when the drag ends. Reordering during the drag moves the items
  under the pointer, which changes the insertion target again and starts a reorder loop: the panel
  flickers and every reorder writes the saved state, which made the app hang. The panel tracks the
  drop target during the drag and applies it when the item is released.
- The round action on the icon of an item that needs a new window carries the same drag gesture, so
  such an item can be dragged as well.
- While an item is dragged, no preview is opened and an open preview is closed. The pointer crosses
  the preview panel during the drag, and a preview that opens and closes again and again captures an
  image on every round, which also made the app hang.
- The panel does not hide while an item is dragged. The pointer leaves the panel during the drag, so
  the automatic hiding would slide the panel away under the dragged item and cancel the gesture.
  The hiding is requested again when the drag ends.
- The proxy is dismissed when the drag ends and when the panel hides, so an interrupted drag cannot
  leave a floating icon behind.
- A drag that stops receiving events is given up. The pointer may be held still outside the panel,
  so no event arrives at all; the state of the mouse button then tells whether the gesture is still
  running. Only a drag without events and without a pressed button is given up, so a held pointer
  does not cancel the drag, and a lost release cannot leave the item stuck in the dragged state.

## Alternatives

- Enlarge the panel frame while dragging. The panel lays its items out along the length axis and
  centres them across the thickness, so a wider frame would shift every item and the drag would
  jitter.
- Let the panel draw outside its frame. A window clips its content, so this is not possible.
- Keep the item visible only while it is inside the panel and accept the clipping. That is the
  behaviour that was reported.
- A tracking session instead of an event monitor. It freezes the app while the pointer is held and
  was therefore rejected.

## Consequences

A dragged item is visible wherever the pointer goes, which is what every drag gesture is expected
to do. The icon and the window title are drawn by the proxy rather than by the panel, so they match
the panel item and stay legible outside the panel.

The drag continues outside the panel and the release is seen, so releasing an item outside the panel
removes it, as expected. The app keeps answering the accessibility API during the drag, so it does
not look frozen.

The panel closes the gap the dragged item leaves right away, so the shelf does not show an empty
slot while the item is in the air. The new position is applied when the item is dropped, so dragging
over the other items never moves them under the pointer.

The panel content is driven by a model instead of a new root view, and the layout frames are kept in
the model instead of in the view state. Writing the frames back into the view state re-renders the
panel on every frame of a layout animation, and because the re-render produces new frames, the
animation never settles: the panel stays busy and the app appears to hang while an item is dragged.
The drag itself does not re-render the panel on every mouse event; only the proxy follows the
pointer.
