# Request deadlines and restored questions

Hermes 1.0.x gives approvals and questions a time limit and, after a gateway restart, brings an open question back. Crew reads none of it: a card just sits until Hermes settles it. New: a quiet "Expires in 4 min" line on the approval and question cards, an honest ended state, and a restored question that says why it is back. Bot Mode only (PLAN.md "Hermes 1.0.0 prompts"; cards in `docs/flows/approval-card.md` and `docs/flows/question-pager.md`).

## What Hermes sends

Upstream: `tui_gateway/contracts/canonical_sessions.py` (`CanonicalPendingPrompt`), `gateway/session_pending_controls.py`, `gateway/session_prompt_restore.py`, `gateway/session_prompt_ledger.py`, restore in `ffd59c92cb` (2026-12-18).

- **Fields** on `approval.request`, `clarify.request` and each `session.resume` `prompts` entry: `timeout_s` (int seconds), `created_at` and `deadline_at` (Unix epoch seconds, float, server clock), `remaining_s` (float, as of the snapshot, only in `prompts`), `restored` (bool, clarify only). `created_at`/`deadline_at` are present only when the prompt has a timeout; none of them are guaranteed ("absent from an owner that predates them").
- **Windows:** approval 300 s, clarify 90 s (profile `clarify.timeout`/`agent.clarify_timeout`; 0 means unlimited, then no fields at all).
- **Expiry:** the server refuses an answer after `deadline_at` (`stale_generation`, field `deadline_at`, "the prompt expired before this answer"). The waiter gives up, the agent carries on without an answer (an approval counts as denied), and viewers get `approval.settled`/`clarify.settled` with only `{prompt_id, execution_generation}`: no reason, so Crew cannot tell answered, expired or withdrawn apart.
- **Restart:** every earlier owner's approval is invalidated and never restored (answering one is `stale_epoch`). An open clarify question comes back in `prompts` with `restored: true` and its original `deadline_at`/`remaining_s` while the turn that asked is still unresolved and the deadline has not passed; answering it queues the answer as the person's next input (not a reply to a live waiter), the first answer wins, Skip is final, and `clarify.settled` follows.
- **`approval_mode`** (`manual`/`smart`/`off`) is session info, not prompt data. Desktop uses it for its owner and YOLO label only; Crew shows nothing for it.
- **Desktop shows none of this.** `apps/desktop/src` never reads `deadline_at`, `remaining_s` or `restored` on prompts (`store/prompts.ts` only gives the respond RPC a 330 s timeout so a stalled socket cannot abandon a live approval). Nothing to mirror, so the HIG decides.
- **Rooms:** `driver_status.pending_actions` carry no deadline. Group approval cards stay as they are.

### Real payloads (crew-test, server running v1.0.7)

The released server does not send the stamps yet; they landed on 2026-12-18 and are in the v1.0.7 canary only. Recorded with `Tests/chat_probe` against crew-test (fixtures in `Tests/fixtures/approvals/`):

- `clarify.request.event.crew-test.v1.0.7.json`: `{choices, execution_generation, kind, multi_select, prompt_id, question, timeout_s: 90}`, no `created_at`, `deadline_at` or `restored`.
- `resume.prompts.clarify.crew-test.v1.0.7.json`: `session.resume` while the question was open, 5 s apart twice: the same entry, `timeout_s: 90` both times, no `remaining_s`. `approval_mode` is absent.
- `clarify.settled.timeout.event.crew-test.v1.0.7.json`: left unanswered, `clarify.settled` arrived 90.1 s after the request with only the two ids; the bot then carried on by itself, and a later `session.resume` listed no prompts.
- No approval could be provoked on crew-test (the bot reports no terminal tool), so approval shapes come from the recorded v1.0.0 fixture (`timeout_s: 300`) and the upstream contract.

So today only `timeout_s` on live events is real. Stamped and restored payloads must be fixtures shaped from the contract (named `*.shaped.json`, like the Gmail ones) until a server that sends them can be probed.

## The deadline Crew keeps

One value per open request, an end `Date` on the **device** clock, never `deadline_at` compared with the device's wall clock (skew of minutes between phone and server is normal, and the Payment card sets the precedent: `receivedAt + (expiresAt - now)`).

1. `remaining_s` present (resume `prompts`): end = receipt + `remaining_s`.
2. Else `created_at` and `deadline_at` present (live event): end = receipt + (`deadline_at` - `created_at`), both server clock, so skew cancels.
3. Else `timeout_s` on a live `*.request` event: end = receipt + `timeout_s` (all that is real today).
4. Else, or `timeout_s` only on a resume entry (elapsed time unknown, a fresh countdown would overstate it): no deadline, no line.

A request already held keeps its end when a later snapshot repeats it without stamps; a stamped snapshot replaces it (it is closer to the server's truth). The end is not persisted: a relaunch re-reads `prompts` and follows the same rules.

## The card line

- **Where:** one footnote, secondary line directly under the header row of the approval card (source row), the send-approval card and the question card (under "<Bot> has a question" and its "1 of 3"). One placement, no icon, no tint, no new surface; the line adds one footnote line to the card height (check the #60 window-height rules and the pinned header and buttons).
- **Text:** "Expires in 4 min", whole minutes rounded up above one minute; "Expires in under a minute" from 60 s. No seconds counter: a 90 s question or a 5 min approval is not a stopwatch, and a ticking digit pulls attention from the question (HIG: avoid constantly changing text that is not the point). It is a string built from the end date and refreshed by a `TimelineView(.explicit([...]))` at the next minute boundary, the 60 s mark and the end, the same pattern as the card timer; nothing ticks per second.
- **Restored question:** the line reads "Asked before Hermes restarted. Expires in 2 min." as one string (or "Asked before Hermes restarted." when no deadline), because the card would otherwise appear out of nowhere. Skip and Send are unchanged; the answer is sent as the person's next message, so the Send label stays "Send".
- **No deadline known:** no line, exactly today's card.
- **VoiceOver:** the line is part of the card's header element (label ends "Expires in 4 minutes"); the minute refreshes do not post announcements. At the end, one "Expired" announcement.
- **Dynamic Type:** the line wraps, capped with the rest of the card text at accessibility size 3; it is part of the scrolling body, never one of the pinned header or button rows, so it cannot raise the window's minimum height.
- **Light and dark, iPhone and Mac:** system secondary colour, same footnote style on both; nothing else differs. No red in the last minute (a deadline is not an error).

## At the end

- **Local end reached:** the line becomes "Expired" (secondary), Allow Once, Deny, Send and the choice rows disable, Skip stays enabled (it only cancels). The card does not vanish on its own: Hermes decides, and `*.settled` usually arrives within a second and removes it as today (`ChatSession`, one path for answered, expired and withdrawn). If the user taps in the gap between the server's deadline and our end, the answer is refused (`stale_generation`, `deadline_at`): treat that refusal as an ended prompt, remove the card, no error banner.
- **No settled arrives** (a lost event, offline): the disabled "Expired" card stays until the next `session.resume`/events replay reconciles it (`ChatSession` already drops requests missing from the incoming list). No timer-driven removal, no retry loops.
- **Composer:** never blocked by a card, expired or not; a message sent while a prompt is open behaves as today.
- **Transcript:** no receipt line (the settled receipt remains in PLAN's "Not built yet"); the bot's own follow-up says what happened.
- **Stale approval after a restart:** a device that stayed connected across a restart still shows the old approval; answering returns `stale_epoch`. Treat it like an ended prompt: remove the card; the next `session.resume` lists none of the old approvals either. Open question below for a notice.

## Surfaces and directions

- **Bot Chat, iPhone and Mac window and inspector's chat:** the cards above; same code path (`RequestCards.swift`, `ApprovalCard`, `SendApprovalCard`, `QuestionCard`), so no per-platform branches.
- **Rooms:** no deadlines on room approvals and rooms show no clarify questions; unchanged.
- **Other Conversations sheet:** shows the same cards from the same model; the line comes with them.
- **Push (crew-push):** unchanged. The push is sent when the prompt opens and APNs already expires approvals after 5 min (`docs/push.md`); the payload has no deadline and the text stays generic. Tapping a push after expiry opens the chat with no card (resume lists none). A restored question sends no new push.
- **Bot list:** Waiting is the server's `session.active_list` state; at expiry the server settles and the 2 s poll drops it. Crew does not compute Waiting from the local deadline (an expired but unsettled card would flip the avatar early and disagree with the server). A restored question makes the bot Waiting only if Hermes reports it so.
- **Local-notification fallback:** unchanged (fires on the transition to waiting).
- **Offline and reconnect:** the end date keeps running locally. Reconnect resumes the session; entries come back with `remaining_s` (rule 1), replacing the end, entries missing from `prompts` are removed. A card first shown while offline cannot exist (it arrives over the socket).
- **Backgrounded or locked:** the `TimelineView` recomputes from the end date on foreground, so a long background shows "Expired" at once.
- **Empty and long-content states:** with no deadline nothing changes; a long command or many arguments still scroll above the pinned buttons.
- **Clock changes:** the end is a `Date`, so a manual clock change on the device can shift the line; accepted (the Payment card has the same property).

## Tests (written with the code)

- Unit: the four deadline rules from payloads (real `timeout_s` events and resume entry, shaped stamped ones), a device clock offset by an hour changes nothing, snapshot without stamps keeps a held end, stamped snapshot replaces it, line text at 300 s, 61 s, 60 s, 0 s.
- Scenario (replay): a stamped approval and a restored question reach the card with the line; `*.settled` removes it; a refusal with `deadline_at` removes it without a banner; each shown failing without the change.
- Probe: crew-test live clarify (real `timeout_s` path, the card ends at the real `clarify.settled`, about 90 s). The stamped and restored paths cannot be probed until the server sends them.
- Renders: approval, send-approval and question cards with the line, "Expired" and restored, iPhone and Mac, light and dark.

## Open questions

1. **Server version gate:** the stamped and restored behaviour is unobservable on crew-test today (v1.0.7 release, stamps in canary only). Ship against shaped fixtures, or wait for a server that sends them? The `timeout_s` line works either way.
2. **Restored answer shape:** `clarify.respond` for a restored question queues the answer as the next input; the reply and the transcript effect (a user bubble, a new turn) are unverified. The card text above assumes "your next message".
3. **Stale approval notice:** silent removal on `stale_epoch`/deadline refusal, or a one-line "Hermes restarted, ask again" notice? Silent is proposed.
4. **Line visibility:** always shown from the start (proposed), or only in the last minute for a 300 s approval?
5. **`restored` on approvals:** the contract has it on clarify only; ignore it elsewhere.
