# Reorder pinned bots and rooms

Drag a tile in the pinned grid to a new spot, like reordering pinned conversations in Messages. Scope: the pinned grid at the top of the bot list only (not the Mac sidebar strip, not chat pins).

## Interaction

- **iPhone and iPad:** long-press lifts the tile with its menu (unchanged); moving the finger from the lift starts the drag, dropping on another tile of the same kind puts the dragged tile in that tile's place and the others shift on drop (no live gap while dragging; the system lift and drag preview carry the feedback). A tap still opens the chat.
- **Mac:** click and drag a tile onto another; click still selects, double-click still opens the chat window, right-click still opens the menu.
- Built on SwiftUI `.draggable` and `.dropDestination` per tile; the lift preview, haptic and per-tile menu are untouched (lift frames with and without `.draggable` are identical).
- Tiles animate to their new places. The Mac sidebar strip and the other readers of the favourites follow the same order.
- The drag payload is the bot name or room id as text, so dropping a tile into a text field pastes it, and a foreign text drop onto a tile is ignored (no match). A private Transferable type is the follow-up if that matters.

## Order

- Bots reorder among bots and rooms among rooms; bots stay before rooms, as in the grid today. A drop on the other kind does nothing and the tile returns. Bots are server data and rooms are per device, so one shared order cannot sync.
- Bots: `ui_meta["hermes-bots"].pinOrder` (Int), written through the same `profiles.configure` compare-and-swap as Pin, so it syncs to the Mac and other devices; Desktop and Hermex keep the key as an unknown one. A reorder writes only the bots whose index changed.
- Rooms: `order` in the per-device `room-layout.json`.
- Pinned items without an order sort after ordered ones (previous ranking: status, then newest). A newly pinned item has none, so it lands at the end. Unpin clears the order, so a re-pin lands at the end. Duplicate copies no order.

## States

- No pins: no grid. One pinned tile: nothing to drop on, a drop on itself does nothing.
- Bots mixed with rooms: see Order.
- Unpin or hide while dragging, or a pin arriving from another device mid-drag: the drop looks the dragged id up in the current favourites and ignores it when it is gone.
- Offline: the bot drop is refused and the tile returns (Pin is disabled offline too); rooms reorder offline, they are local.
- Failed write or revision conflict: the list's "Something Went Wrong" alert, or a reload and retry (3 tries) like Pin. Writes for a reorder run together, so the grid settles in one step; if one fails, the alert shows and the grid shows what the server accepted (a mixed order is possible until the next reload).
- Another device reordering: the roster reload moves the tiles with the same animation.
- Light and dark: no new visuals.
- Long names and accessibility sizes: tiles are unchanged. VoiceOver: reordering by drag is not exposed (known gap, no Move Earlier or Later actions yet); Unpin and Pin stay in the menu.

## Verification

- Unit: `PinnedReorderTests` (order, new pin last, meta round trip, room move across a relaunch, re-pin last), shown failing without the sort.
- Not covered: a drag after the lift on the simulator (the AXe tools cannot hold then move) and a recorded-server round trip of `pinOrder`.
- Private iOS simulator: long-press lift and menu frame with the change equals the frame without it.
