# Reactions (tapbacks)

User request 2026-12-03: "support them". Judged by Messages tapbacks.

## What Hermes v0.23.6 gives us

- `message.react {session_id, row_id | newest_role, emoji | null, author: "user"}`: one reaction per author per message, a different emoji replaces, the same emoji again clears (store docstring), `null` clears. Returns `{row_id, reactions: [{emoji, author, at, seen?}]}`. Not gated by any setting.
- Reactions persist in the row's `display_metadata.reactions`, so REST history carries them (`Tests/fixtures/chat.reactions.contract.v0.23.6.json`).
- Bots react with `react_to_message` (desktop_ui toolset, gated by `display.message_reactions`, both off for Crew sessions). Crew never enables it, but renders agent reactions found in history and handles a `message.reaction {row_id, reactions}` event.

## Surfaces

| Surface | Behaviour |
| --- | --- |
| Your bubble | Badge overlaps the top leading corner, like Messages. |
| Bot reply (no bubble) | Badge sits under the reply text, leading edge, hugging it. |
| Badge | Capsule in a regular material with a separator stroke, up to two emoji: the bot's first, then yours (one per author). VoiceOver: "You reacted X, Bot reacted Y". |
| iPhone | Long press a bubble or reply: the context menu starts with a horizontal row of six (heart, thumbs up, thumbs down, ha ha, !!, ?) as a palette `ControlGroup` of toggles; yours is highlighted. Tapping it again clears. |
| Mac | Right click: "React" submenu with a checkmark on yours (bubbles: SwiftUI menu; replies: the existing `NSTextView` menu, next to Reply). |
| Replace / clear | Tap another emoji to replace, the same one to clear (sent as `null`). |
| Optimistic | The badge changes at once; the server's list replaces it on reply. |
| Not yet persisted | A just-finished last turn has no row id: the call uses `newest_role` (user for the bubble, assistant for the reply), the returned `row_id` is stored on the turn. Older turns without a row id offer no menu action. |
| Streaming, queued, waiting | No reaction row: the message is not final or not sent. |
| Offline or error | The badge reverts, `ChatSession.failure` is set, which already plays the error haptic. |
| Other devices | Reactions arrive with history, so they show after the chat is reopened or reattached (`sync(to:)` only reloads when the read position moves). A `message.reaction` event updates live. |
| Light and dark, long content | Material and system colours only; the badge never wraps, the reply keeps its width. |

## In and out

- In: Bot Chat user bubbles and final replies.
- Out: command output, steer answers, work-log notes (not messages with their own row), group rooms (`GroupSession` has no `message.react`; rooms are a separate event log with no row ids) and the Other Conversations sheet (read-only previews of other sessions, no live runtime to react through).
