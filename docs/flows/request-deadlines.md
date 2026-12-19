# Request deadlines

Hermes gives approvals and questions a time limit. Crew showed none of it: a card sat until Hermes settled it. New: a quiet "Expires in 4 min" line on the approval, send-approval and question cards, and an honest ended state. Bot Mode only (PLAN.md "Hermes 1.0.0 prompts"; cards in `docs/flows/approval-card.md` and `docs/flows/question-pager.md`).

Scope is what Hermes v1.0.7 sends (what crew-test runs). The stamps that landed upstream on 2026-12-18 (`created_at`, `deadline_at`) and restored clarify questions after a gateway restart (`restored`) are in the v1.0.7 canary only; Crew reads none of them until a release sends them (PLAN.md Decisions).

## What Hermes v1.0.7 sends

Recorded with `Tests/chat_probe` against crew-test (fixtures in `Tests/fixtures/approvals/`):

- `clarify.request` event: `{choices, execution_generation, kind, multi_select, prompt_id, question, timeout_s: 90}` (`clarify.request.event.crew-test.v1.0.7.json`). An approval carries `timeout_s: 300` (the recorded v1.0.0 approval fixture; none could be provoked on crew-test, the bot has no terminal tool).
- `session.resume` `prompts` entry while the question was open, twice 5 s apart: the same entry, `timeout_s: 90` both times, no `remaining_s` (`resume.prompts.clarify.crew-test.v1.0.7.json`). So on v1.0.7 a request seen only through `session.resume` has no known time left.
- Left unanswered, `clarify.settled` arrived 90.1 s after the request with only `{prompt_id, execution_generation}` (`clarify.settled.timeout.event.crew-test.v1.0.7.json`): no reason, so answered, expired and withdrawn look the same. The bot carried on by itself; a later resume listed no prompts.
- Answering after that (`clarify.respond`, 97 s after the request): refused with RPC error code 4001, message `stale_generation` (`clarify.respond.late.refusal.crew-test.v1.0.7.json`). Upstream also refuses an expired answer as `stale_generation` and an approval from an earlier owner as `stale_epoch` (not provoked).
- Desktop never reads any deadline field on prompts. Nothing to mirror; the HIG decides. Room approvals carry no deadline and stay as they are.

## The end Crew keeps

One end `Date` per open request on the **device** clock, so server and phone clock skew cannot matter:

1. `remaining_s` present (a `session.resume` entry from a server that sends it): end = receipt + `remaining_s`. Replaces any end already held.
2. Else `timeout_s` on a live `approval.request`/`clarify.request` event: end = receipt + `timeout_s`.
3. Else no end and no line: a request seen only through `session.resume` on v1.0.7 (no `remaining_s`), and `srq-` server requests.

A reconnect keeps the end already held: a resume or replay that repeats the request without `remaining_s` does not touch it. The end is not persisted; a relaunch re-reads `prompts` and follows the same rules (so after a relaunch on v1.0.7 there is no line).

## The card line

- **Where:** one footnote, secondary line directly under the card's title (approval: under the question; send approval: under "<Bot>'s <connection>"; question: under "<Bot> has a question"). No icon, no tint, no new surface, one footnote line of height; it is not one of the scrolling rows.
- **Text:** "Expires in 4 minutes" is the system's self-updating `Text(.currentDate, format: .reference(to: endsAt, allowedFields: [.minute]))` inside "Expires …", so no seconds counter and no refresh schedule of ours; "Expired" at the end. Only a `TimelineView(.explicit([endsAt]))` in `RequestDeadlineScope` switches to the expired state. Shown from the start.
- **VoiceOver:** the line is plain text; minute changes post nothing. Reaching the end posts one accessibility announcement, "Expired".
- **Dynamic Type, light, dark, iPhone, Mac:** footnote style, system secondary colour on both platforms, no red.
- **No end known:** no line, exactly today's card.

## At the end

- **Local end reached:** "Expired". Allow Once, Allow/Review, More Choices (approval), Allow Once (send approval), and Next/Send (question) disable. Deny and Skip stay enabled: they only cancel. The card does not vanish by itself: Hermes decides, and `*.settled` arrives about when the end does and removes it (the same path as an answered prompt).
- **Skip or Deny on an expired prompt:** Crew sends it as for any answer. If Hermes accepts it, the card is already gone. If Hermes refuses it (`stale_generation`/`stale_epoch`), the card goes the same way. The late refusal was recorded for a clarify answer; Skip on an expired question was not probed separately.
- **A refused answer** (RPC message starting `stale_`, e.g. an answer between Hermes' deadline and the card's end, or an approval left over across a gateway restart) removes the card and shows no banner. Other errors still show the error banner.
- **No `*.settled` arrives** (a lost event, offline): the disabled "Expired" card stays until the next `session.resume` or events replay no longer lists it (`ChatSession` already drops requests missing from the incoming list). No timer-driven removal, no retries.
- **Composer:** never blocked by a card, expired or not.
- **Transcript:** no receipt line; the bot's own follow-up says what happened.

## Surfaces and directions

- **Bot Chat, iPhone and Mac window:** the same cards and code path (`RequestCards.swift`, `ApprovalCard`, `SendApprovalCard`, `QuestionCard`), wrapped in `RequestDeadlineScope` by `ChatView`, so the Other Conversations sheet gets it too. The Request Details sheet is presented outside the scope and is not disabled; a refusal there removes the card as above.
- **Rooms:** no deadline fields, no line.
- **Payment cards:** keep their own countdown.
- **Push (crew-push):** unchanged. It is sent when the prompt opens and APNs already expires approvals after 5 min (`docs/push.md`). Tapping it after expiry opens the chat with no card.
- **Bot list:** Waiting stays the server's `session.active_list` state; at expiry the server settles and the 2 s poll drops it. Crew does not compute Waiting from the local end.
- **Offline and reconnect:** the end keeps running locally; the resume after reconnect reconciles the list (rule 1 applies if the server sends `remaining_s`).
- **Backgrounded or locked:** the timeline recomputes from the end date on foreground, so a long background shows "Expired" at once.
- **Clock changes:** the end is a `Date`; a manual device clock change shifts the line (the Payment card has the same property).

## Verification

- **Unit and replay (`Tests/CrewTests/RequestDeadlineTests.swift`), each shown failing when its rule is broken:**
  - A live recorded clarify event ends 90 s from receipt (fails when `ServerRequest(liveEvent:)` ignores `timeout_s`; absent on main).
  - The recorded resume entry has no end (`request.endsAt == nil` fails when `timeout_s` is read for resume entries).
  - A resume entry with `remaining_s` ends that far ahead; `created_at`/`deadline_at` are ignored.
  - A reconnect keeps the held end, and a snapshot with `remaining_s` replaces it (`abs(corrected.endsAt - 10) < 2` fails when `open` does not update a held request).
  - The recorded refusal (`code 4001`, `stale_generation`) ends a prompt without a failure, and other errors do not (`.endsPrompt` fails when it does not match `stale_`).
- **Real server:** the live `timeout_s` and the late-answer refusal were recorded on crew-test (about 2 min per probe: `Tests/chat_probe/run.sh late-answer`). The stamped and restored shapes are deliberately not covered.
- **Renders (macOS, light and dark):** `chat-approval-command`, `chat-question` and `chat-question-expired`. The expired state (disabled Send and choices, Skip enabled) is checked by the `chat-question-expired` render, not a unit test.
