# Subagent activity

A bot that hands work to a background subagent ends its turn at once ("Worked for 21s") while the subagent keeps working for minutes; its result comes back later as a new turn. Until now Crew showed nothing in between: the chat read finished and the bot list read idle. Hermes v0.23.6 exposes the state, and Hermes Desktop shows it in two places: the sidebar dot (`subagent.roster`, app-wide) and the chat's composer status stack (`subagent.list` plus `subagent.*` events). Bot Mode's own plugin (`hermes-bots`) calls neither; both live in the Desktop shell it runs in.

## Data (recorded on crew-test, `Tests/fixtures/scenarios/subagent-activity`)

- `delegate_task` on a Desktop-style session always runs top-level children in the background: the tool result is `{status: "dispatched", mode: "background", delegation_id, subagent_ids}`, the turn ends, and the child's result re-enters as a new user row (`display_kind: async_delegation_complete`, rendered by `noticeText` as "Background work finished") followed by the bot's own reply turn.
- `subagent.roster {profile}` returns `{sessions: [{session_id, subagents, background}]}` for conversations (stored ids) in that profile that have live top-level children or background processes. It needs no `session.resume`, so it answers after an app reopen. Without `profile` it answers for the default profile only (recorded: `[]` for crew-test's chat), so Crew asks once per bot.
- `session.active_list` reports the parent `idle` for the whole run (recorded: 14 s of `subagents: 1` with the session idle), so it cannot show this.
- `subagent.start`, `.progress`, `.tool`, `.thinking` and `.complete` arrive as session events with the runtime id, `subagent.list {session_id}` returns the live rows (`subagent_id`, `goal`, `started_at`, `status`, `depth`). A new `prompt.submit` on the parent while a child runs is accepted (`status: streaming`), unlike the busy-elsewhere refusal (4090).
- Not used: `subagent.tail`, `subagent.interrupt` and `subagent.steer` (Stop and steering of a child are out of scope), `background` process counts (a running terminal process is not a subagent; the list ignores them), `delegations` (recently failed units).

## Surfaces

- Bot list row, pinned tile, Mac sidebar strip badge, sorting and the chat avatar badge: the bot reads Working while `subagent.roster` lists its canonical session (`id` or `resolvedID`) with `subagents > 0`, unless the live status already says Working or Waiting (those win). No new status, copy or colour. When the follow-up turn runs, `session.active_list` takes over without a gap; when the roster empties the bot returns to unread or idle.
- Bot chat, iPhone and Mac: while the chat has a running subagent and no live turn of its own, the transcript ends with the existing live work header: "Subagent working for 40s" (or "2 subagents working for 40s") with the waiting dots and a chevron; the tertiary line under it is the goal (the first one when there are several); tapping the header lists every goal as a note. The elapsed time counts from the earliest start. It has no Stop button (Stop interrupts the parent turn, not the child) and does not queue sends.
- The row yields to any live turn (the follow-up, or a reply to a message sent meanwhile) and returns if a child is still running when that turn ends. When the last child completes the row goes; the result then lands as the notice "Background work finished" and the bot's reply, streaming as before.
- Placement: the row is the transcript's last row, so it sits above any request card, the teammate-waits card and the composer, which are unchanged; it yields to the busy-elsewhere row (that row is a live turn elsewhere, this one is not). The Mac main window and the Mac chat window show the same row. The bot row keeps its preview and time (the bot's last message, "Worked for 21s" stays as the chat's last turn); only the status word changes, and the bot sorts with the other working bots.
- Sends stay normal: the composer is idle and sends go out at once, because Hermes accepts them. The busy-elsewhere row and its send queue are unchanged and still driven by `session.active_list` only.
- Push, inspector, rooms and Other Conversations: unchanged (a room or other conversation is not a Bot Chat).

## Sources and cadence

- The chat takes `subagent.start` and `subagent.complete` events as they come (child rows with a depth above 0 are ignored, as Hermes' own roster does), seeds from `subagent.list` when it attaches or reattaches (app reopened mid-run, reconnect), and re-reads it every 5 s while the chat is on screen (Desktop's safety net, and how a delegation started from Desktop or another device appears). A read that was sent before an event arrived is discarded, so events stay authoritative.
- The bot list reads `subagent.roster` for every bot every 10 s (Desktop's cadence), and every 2 s for a bot already known to be delegating so a finished child clears quickly. A failed read keeps the last answer. An older server answers method not found (-32601): Crew stops asking until the connection changes.
- All polling runs inside the bot store's existing 2 s tick, which only runs while the app is active (foreground, or a Mac with a busy bot), and the chat's read only while its screen is active.
- Bot list Working from a delegation never feeds the chat's busy-elsewhere state, so it can neither show that row nor queue sends.

## States

- Empty: no child, no row, no gap.
- App reopened mid-run: the list shows Working from the first roster read; the open chat shows the row after its attach seeds from `subagent.list`.
- Offline: the last known rows stay, as for the other live rows; the reconnect re-reads.
- Failure: a failed child still produces a `subagent.complete` (status failed or interrupted) and a result turn, so the row goes and the notice and the bot's reply explain it; Crew adds no separate failure UI.
- Long goal: one line, truncated; the full text is in the expanded list.
- VoiceOver: the header reads "Subagent working for 40s", the line reads the goal.

## Verification

Scenario tests replay the recorded roster, list and events: the list reads Working during and not after, the chat shows the row during, yields to the follow-up and goes after, a send during the run goes out (not queued), a stale roster after the follow-up does not light Working again. Render `chat-subagent-working` on iPhone (the bot row and pinned tile use the existing Working treatment, `sidebar`). Not covered: a recorded failed or interrupted child (the spec leans on Hermes' contract that every child produces a completion; a missing one clears at the next 5 s read of an empty list), a Mac render (the row is the shared WorkLog header), and a delegation started from another device.
