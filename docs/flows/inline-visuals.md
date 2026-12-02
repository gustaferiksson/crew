# Inline visuals and new components: replies that draw, not just cards

User request (2026-12-02): "I just want us to have better and more advanced UI formats so my agents prefer to do cooler stuff. Everything doesn't need to be inside a card in our conversation." And: "make it more flex". Today every `a2ui` block is a compact preview that opens a sheet (iPhone, iPad) or expands in place (Mac), so a chart or map hides behind a tap, and `Sources/Profile/crew-ui.SKILL.md` reads as a rulebook ("The root is always a Card"), which gives a bot little reason to reach for visuals.

Three parts, shipped as small PRs: (1) inline visuals, (2) new components, (3) the skill rewrite, which ships with PR 1 and gains the new components with each later PR. Parts 1 and 3 are PR 1; part 2 is PR 2 and PR 3.

Apple's precedent: Messages shows a link preview, a map or a photo strip right in the thread, and keeps the compact "open me" bubble for app messages that have their own experience (Apple Pay, polls). Crew keeps the same split: showing is inline, doing is a card.

## Part 1: inline visuals

### What makes a block inline

One rule, decided from the live surface when the block finishes (`SurfaceBlock`, from `model.rootNode`):

- **Card:** the root component is a `Card`, or the tree holds anything stateful or that talks back: `Button`, `CheckBox`, `TextField`, `ChoicePicker`, `DateTimeInput`, `Slider`, `Stepper`, `Timer`, or `Steps` with a timed step. It shows as the compact preview, exactly as in `docs/flows/compact-cards.md`.
- **Inline:** every other block. The surface draws in full inside the reply, in order with the prose around it, with no glass shell, no preview row, no chevron.

A `Card` root always wins (the bot said "this is a card"), so a chart in a Card stays compact. A bot that puts inputs under a non-Card root is not an error: the block falls back to a card, and `CardSummary` already finds a title from the first Header or Text. The skill tells bots to wrap interactive things in a Card so this never surprises them. Classification is one pure function over the node tree (`isInline(root:)`), next to `CardSummary`.

Local, stateless handoffs (Add to Calendar, Directions, a tapped image or link) do not talk back to the bot, so they are inline-safe and do not count as interactive. They are not disabled while a turn runs (nothing is sent).

### How it draws

- `SurfaceBlock` draws `Surface(viewModel:catalogs:)` directly for an inline block: no glass, no 20 pt card padding. The `Header` draws in full (symbol, title, subtitle, hero image) as a section heading; it is not hidden (`hiddenHeader` stays card-only).
- **Width:** leading, the reply column's full width up to the same 560 pt max as cards (the existing cap, so charts and tables do not stretch across a wide Mac window). Narrow (chat column minimum 320 pt): components already size to the container; `Table` scrolls horizontally inside it (existing `CrewTable`); `Gallery` and `Stat` wrap (below).
- **Spacing:** the reply's own 12 pt between blocks (`replySpacing`, the VStack spacing in `ReplyText`); nothing new. Inline sizes (chart 200 pt, map 200 pt, hero 160 pt) are the existing component values.
- **Tinted backgrounds:** none. Components use semantic colours, so light and dark need no extra work.

### Surfaces

- **Transcript:** Bot Chat and rooms on iPhone, iPad and Mac, Mac chat windows and the Other Conversations sheet all render `SurfaceBlock`, so inline works everywhere with no per-host code. No expanded set, no `openedCard`.
- **Streaming:** the half-written block draws the healed partial surface as it arrives (`SurfaceStore.preview`), non-interactive and with animations off. Until the root component is known, today's dimmed "Preparing card…" preview shows. The finished block decides the final mode, so a block that turns out to hold a Button flips from inline to a preview when the reply finishes (rare; the skill says inputs go in a Card).
- **Card updates:** same rules as `docs/flows/card-updates.md`. Re-sending a surfaceId replaces the visual at its new turn, the older turn shows its one-line "updated below" pointer, the "Updated" caption sits under the newest, and update-only replies show "Updated <title>". `SurfaceStore.present` and `owners` cover inline ids too, so those lines work unchanged. A re-send that changes mode (card to inline or back) just draws in the new mode.
- **Pinning:** inline visuals never pin. `sync` feeds only card-mode surfaces into `cards` (so `newest`, the pinned chip, auto-pin and the widget never see an inline one), and an inline block has no context menu entry for Pin. If a pinned card id is re-sent as inline, it leaves the pin set like any surface that left the transcript. `CardSummary` is unchanged and still reads title and subtitle for the "Updated <title>" line.
- **Mac text selection and copy:** `ReplySegment.card` is just the "surface" segment; inline blocks use it as they do today, so prose segments around a visual select and copy as before and the visual itself is not selectable text. iOS select-in-place has the same split. Copy on iOS keeps its current condition (a reply with only a block offers no Select).
- **Search:** server-side over the raw reply text, unchanged. A hit in an inline visual's text highlights the turn; nothing opens.
- **Speech and Siri:** `BotAnswer.speech` skips code blocks, so a visual is silent and the prose carries the answer, as for cards.
- **Bot-list preview and push text:** `cardlessReply` shows the prose, else the Header title, else "Card". Unchanged; the skill requires prose, so the fallback is rare.
- **Hermex and Desktop:** the block shows as a code block there, so the prose must carry the answer on its own (already a skill rule, kept).

### States

- **Invalid block:** the existing "Couldn't display this card" disclosure. Offline, nothing changes (a visual needs no server; remote images show the existing placeholder).
- **Long content:** a wide table scrolls inside the reply (Mac still grows to the table's width up to the column only for cards; inline tables keep the 560 pt cap and scroll). A tall chart keeps its fixed height.
- **VoiceOver:** each component keeps its own label (chart summary, table, map markers); the block is not wrapped in one button. Dynamic Type: text components scale as today, fixed-height charts and maps do not.

### PLAN.md Decisions line to add

- Inline visuals (user request 2026-12-02, spec `docs/flows/inline-visuals.md`): an `a2ui` block whose root is not a `Card` and whose tree holds no stateful or talk-back component (Button, CheckBox, TextField, ChoicePicker, DateTimeInput, Slider, Stepper, Timer, timed Steps) draws in full inside the reply, with no glass shell and no preview row, never pins, and has no sheet. A Card root, or any such component, keeps the compact preview. This narrows "Compact cards" (every card is a preview) to cards, and replaces the skill's "The root is always a Card" with "interactive things go in a Card".

## Part 2: new components

All are `crew/v1` components (`CrewCatalog.swift`, one schema plus one view each, SF Symbols and semantic colours, the existing `toneSchema`). All are display-only or local handoffs, so all are inline-safe.

First batch, five, ordered by value to a reply and by cost:

1. **Stat:** `items: [{label, value, delta?, tone?, symbol?}]`. Big number (`.title.bold`, monospaced digits), caption label, optional delta in the tone colour with an arrow symbol. A flowing grid (`LazyVGrid`, adaptive 140 pt minimum, which is two per row on a 320 pt column and three or four on iPad and Mac). The "key numbers" a chart reply lacks; cheapest.
2. **Gallery:** `items: [{url, caption?, link?}]`, `style: "grid" | "strip"`. Grid of up to 3 columns with 4 pt gaps and 12 pt corners, or a horizontally scrolling strip; images through `CachedImage`, cropped to fill, 1:1 tiles. A tap opens the image (`link`, else the URL) through the existing in-app browser routing (`docs/flows/in-app-browser.md`). More than 12 items show 12; the skill says 3 to 9. Broken image: the existing placeholder tile.
3. **Timeline:** `items: [{time, title, detail?, symbol?, tone?, done?}]`. A vertical rail (2 pt line, 24 pt symbol dots in the tone colour, `done` filled) with the time as caption above the title. For itineraries, schedules, build or order history; replaces the "h4 per day over KeyValue" shape and works inline.
4. **Add to Calendar:** `title, start, end?, allDay?, location?, notes?` (ISO 8601). One bordered button row ("Add to Calendar" with the event summary under it). Permission, checked in docs and to be confirmed in the build: iOS presents `EKEventEditViewController`, which since iOS 17 runs out of process and needs no calendar permission and no usage string; the user sees Calendar's own add sheet and confirms. The Mac has no `EKEventEditViewController`, so it writes a temporary `.ics` and opens it with the default calendar app (Calendar's own import sheet): no entitlement, no permission prompt, never silent. If either path turns out to need a prompt, the component is dropped from the batch and listed as later rather than shipping a prompt.
5. **Directions:** `name, latitude, longitude, mode?: "driving" | "walking" | "transit"`. One button row ("Directions" with the place name) calling `MKMapItem.openInMaps` with the launch option for the mode, the same call the Map component's "Open in Maps" already makes (`CrewChartMap`), so no permission and no new entitlement. Real coordinates only, as for Map.

Later, in this order: Gauge (SwiftUI `Gauge`, ring or linear), Weather row (symbol, high and low, a Stat-like strip; Chart plus Stat covers most of it), Link preview (`LinkPresentation`, fetches metadata from the device, so a network and privacy question), Add to Reminders (full Reminders access prompt, a real permission cost), Contact card, Quote or callout.

Each new component's data must stay strings and numbers (no bindings), as for Header and Table, so `CardSummary` and `isInline` need no knowledge of it, and the 64 KB block cap and 8 KB context cap are unchanged.

## Part 3: the crew-ui skill rewrite

Rewrite `Sources/Profile/crew-ui.SKILL.md` to invite, not command. Shape:

- **Opening:** one short paragraph. Crew draws replies natively; a good reply shows things (a chart for numbers over time, a map for places, a table for a comparison, stat tiles for key numbers) instead of describing them, and mixes several in one reply with prose between. The `description` line lists what it is for in a few concrete words ("charts, maps, tables, galleries, timelines, recipes, lists, forms").
- **Two kinds of block:** a *visual* (root is a Column; draws inline in the reply; for showing things) and a *card* (root is a Card; compact, opens on tap; for things the user acts on: recipes, checklists, forms, decisions, anything with buttons or inputs). One sentence on each, then "put anything with inputs or buttons in a Card".
- **Encouragement:** draw one whenever it would help, without being asked; several blocks per reply are fine; use a different surfaceId per block; answer short facts in plain prose.
- **Hard rules only:** prose first and carrying the answer (other apps show code), valid JSON, `"version": "v0.9"`, createSurface then updateComponents (then optional data), flat component list with one `"id": "root"`, https images only, real coordinates and URLs only, under 64 KB, re-send the whole block with the same surfaceId to change it, the data-model and `scale` rules for recipes, the action message format. These already exist and move over largely as they are.
- **Component reference:** the existing list plus the new components as they ship, each with one line on what it is for and its exact property names.
- **Examples:** keep the existing card examples (decision, recipe, shopping list, carousel) because `A2UIFixtures` and the tests pick them out by content; turn the chart example into an inline visual (root Column, Header and Chart and Stat, no Card) and add one example that mixes two visuals in one reply. Fewer rules in prose, more examples.

Versioning: bump `version: 11` to `12` in the skill's front matter. `installCrewUISkill` (`CrewUISkill.swift`) PUTs the bundled copy when the installed `crewUISkillVersion` is lower, so installed bots pick it up the next time Crew checks; later PRs that add components bump it again.

## Split into PRs (about 60 min each)

- **PR 1, inline visuals and the skill rewrite:** `isInline`, `SurfaceBlock` inline branch, `SurfaceStore.sync` card-only `cards`, skill v12, PLAN.md line. No new components. Shippable alone: charts, maps, tables, key facts and carousels already exist.
- **PR 2, display components:** Stat, Gallery, Timeline, plus their skill entries (v13).
- **PR 3, handoffs:** Add to Calendar and Directions, plus their skill entries (v14). Includes the permission check above.

## Verification (kept minimal)

- Unit tests in `Tests/CrewTests`:
  - `isInline` over the recorded card fixtures (`Tests/fixtures/chat.a2ui-*`, all stay cards) and over three small inline blocks (chart in a Column, a table, a Column holding a Button, which must be a card). The last two fail without the function.
  - Pinning: replaying a transcript with an inline block leaves `SurfaceStore.newest` on the earlier card.
  - Skill: `crewUISkillVersion` of the bundled skill is 12 and above the old copy (existing install and upgrade tests in `NewBotRichUITests` keep covering the PUT); `CrewUISkillTests.everySkillExampleBuildsACardWithAHeader` is updated so inline examples are checked for building without a Card, not for a Header.
- One render per new visual to check it looks right, by `./snapshot.sh`, name given explicitly, one platform each as the change allows: PR 1, an inline chart reply (iPhone, light) plus the same on the Mac in dark if the Mac is unlocked; PR 2, one `chat-a2ui-components` render of Stat, Gallery and Timeline (iPhone); PR 3, one render of the two handoff rows (iPhone). Say so in the PR when a Mac render is blank because the Mac is locked.
- `./build.sh` for both platforms with zero warnings and `scripts/lint-ui.sh` before each PR. No UI tests, no real-server probe (no server traffic changes; the skill is checked on a `crew-test` bot only if the user asks).
