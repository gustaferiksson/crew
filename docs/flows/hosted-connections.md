# Hosted connections: Add Connection on Nous' connector service

Hermes Desktop 1.0.0's Connections page runs on Nous' hosted connector service (Composio behind it) through `connectors.*` gateway RPCs. Crew's Add Connection (#346) lists `GET /api/mcp/catalog`, which answers `{entries: []}` on 1.0.0 (`POST /api/mcp/catalog/install` answers 410), so today's gallery is empty. This spec rebuilds Add Connection on the hosted verbs, keeps Custom Connection on the per-bot `/api/mcp` path, and follows Desktop's page. 1.0.0 only, no fallback for older servers (PLAN.md's Hermes 1.0.0 line). Supersedes #404's client-secret plan for every app the hosted catalog lists (Gmail, Calendar, Drive, Docs, Slack, Notion, Linear, Jira, Asana, Box and 50 more), and removes #325's wait for pre-registered OAuth vendors for the same apps.

## What the server does (probe 2026-12-11 on crew-test, hermes-agent v1.0.0 source)

- **Cookie auth works.** `/api/ws` with Crew's normal ticket accepted `connectors.catalog`, `list`, `accounts`, `policy.get` and `tools` with `profile: crew-test`. Fixtures: `Tests/fixtures/connectors/*.v1.0.0.json` (scrubbed), probe `Tests/connection_probe/run.sh connectors` (reads only).
- **Catalog:** 60 apps, each `{slug, name, description, category, logo_url}`. The server groups them itself in 8 categories (Developer 24, Files and docs 8, Work management 7, Data and monitoring 7, Sales and support 6, Communication 5, Commerce 2, Design and media 1), so Desktop's JS-only taxonomy (98 apps, "Suggested for you") is not needed. 33 slugs end in `_mcp` and 17 descriptions are the generic "Use X through Hermes". `logo_url` is always `https://logos.composio.dev/api/<slug>`.
- **Logos are SVG** (`image/svg+xml`, 1 to 2 KB, `cache-control: public, max-age=432000, immutable`; `?format=png`, `.png` and `?size=` all still answer SVG). `NSImage(data:)` decodes one on macOS 27 (checked); ImageIO lists no SVG type, so `AsyncImage` and `UIImage(data:)` on iOS are unverified (D1).
- **List:** `{available: true, connectors: [{connector, enabled, connected, connection_status, status_reason, gateway_disabled_tools}]}`, 60 rows (the same slugs), none connected, all `enabled`. The order starts gmail, googlecalendar, notion, slack, supabase, googledrive, googledocs, linear, airtable, jira: curated popular first (intent unverified).
- **Accounts:** `{accounts: []}`. **Policy:** every layer (org, role, member) `unrestricted`. The same member revision came back for all 8 profiles on the server.
- **Tools:** one slug returns `toolkit_version`, `etag`, `fetched_at`, and tools with `name, description, facet (read|write|destructive|unclassified), hints, deprecated`.
- **Identity:** the calls only work with a Nous identity (a guest one is minted on the first connect when signed out, `tools/connectors/gateway/config.py`). Whether this server's identity is a guest or a signed-in account is not in any read; Crew doesn't need to know.
- **Not probed (writes):** connect, policy.set, accounts.rename and remove. Their shapes come from the source (below).

## Settled from source: per account, not per bot

- `connectors.policy.get/set` and `connectors.accounts*` act on the **Nous account behind the profile's `auth.json`** (`managed_tool_gateway.py`: a profile created with `share_auth` has none of its own and uses the root one). `profile` only picks which auth.json. The write is the account's **member layer** on the portal (`compose_connector_write`: `{scope: "member", disabledConnectors | connectors}`), with org and role layers above it. All 8 profiles on the server returned one revision, so every bot shares one account and one policy.
- So Desktop's "choose which agents use each app" switch is **account-wide** whenever agents share a sign-in, which is every Crew bot (`mirror_credentials` is on by default). A truly per-agent app list needs a separate Nous sign-in per bot, which Crew can't create (no Nous login flow in Bot Mode).
- The one real per-bot gate is the profile's `config.yaml` `tools.connectors.enabled` (default true; `tools/connectors/gateway/config.py`, `connectors_available()` is the check_fn of `manage_connections` and the connector tools). Off: that bot's model never sees hosted apps at all. It is all hosted apps at once, not per app. Writable with the `PUT /api/config?profile=` path Crew already uses for config edits.
- **Connected but policy off:** the gateway refuses the call with the policy reason ("not allowed by your organization's policy"), and the app stays connected. **Policy on but not connected:** a call returns the connection-required payload and the model may call `manage_connections`, which opens a `connection.request` event (Crew ignores it today; #404 layer 8).
- **When a change reaches a chat:** account connect, disconnect and policy changes are read by the gateway at call time and tool search time, so no reload is needed for hosted apps (unverified end to end, the owner's one real connect settles it). `tools.connectors.enabled` changes the tool list, so it applies to new chats, like `enabled` on an MCP server today; the footer says so.
- **Status values:** `connection_status` and account `status` are `pending | active | failed | expired | revoked | inactive`; `status_reason` is free text from the portal (shown as is, secondary). A `list` row is `connected` when an account is `active`.
- **Connect lifecycle** (`methods_connectors.py`, `tools/connectors/managed.py`): `connectors.connect {owner: {type: "account"}, connectors: [slug], reconnect, alias?, connection_id?}` returns an operation `{op_id, seq, deadline_at, settled, targets: [{name, state, connect_url, connection_id, alias, detail}]}`. Target states: `pending, initiated, connected, skipped, failed, expired, not_connected`. The link is `connect_url` on the target (valid for the operation's deadline, and `LINK_STILL_VALID` or `REISSUE_REFUSED` come back for a repeat). The server polls the account every second and flips the target to `connected` when the vendor finishes, so Crew only polls `connectors.operation.status {owner, op_id}` (every 2 s while the sheet or the row is on screen) until `settled` or the target leaves `initiated`. `connectors.operation.wake` (Desktop's `hermes://connections/done` return) is optional. Errors: 4031 `CONNECTORS_UNAVAILABLE`, 4032 `NEEDS_NOUS_AUTH`, 5034 `CONNECTOR_REQUEST_FAILED` with guest-setup text, 4090 `ALIAS_TAKEN` and `POLICY_CONFLICT` (policy changed: reread and retry once).
- **Unavailable:** `connectors.list` answers `available: false` when the gate is closed (the account isn't enabled for managed tools, `tools.connectors.enabled` is off for this profile, or a guest isn't allowed); every other read then answers 4031.

## Surfaces

| Surface | Change |
|---|---|
| Add Connection sheet (iPhone, Mac) | Rebuilt: Custom Connection, then hosted apps with logos in the server's categories; a row connects |
| Bot inspector, Info > Connections (iPhone page, Mac column) | Gains a Hosted Apps part: this bot's master switch and the connected apps; MCP servers rows stay as they are |
| Connection page | Hosted app variant: account, status, tools by facet, Reconnect, Disconnect (account-wide) |
| New Bot Advanced > Connections | Unchanged (copies config servers); gains a "Hosted Apps" switch only if D5 says so |
| Add to Other Bots | Not for hosted apps (the account is shared); stays for config servers |
| Chat, bot list, push, rooms, Mac menus | Untouched. A `connection.request` card is #404 layer 8, separate |

## Add Connection sheet (iPhone and Mac)

Same container as today: sheet from `BotInspector`'s Form, NavigationStack, title "Add Connection", Cancel; iPhone `.searchable`, Mac 420 x 560 pt with the search field as the Form's first row (PLAN.md sheet rules).

1. **Custom Connection** row first, unchanged (per bot, `/api/mcp`).
2. Footer-less sections in this order: **Popular** (the first 8 in `connectors.list` order that are not connected), then one Section per server category, alphabetical by name, empty ones hidden. An app shows once (Popular wins), so categories skip those 8. While searching, only matching categories show, no Popular.
3. A row: 28 pt logo tile, name (one line), description (two lines, secondary), trailing state: nothing, **Connect**, or "Connected" (disabled row, checkmark) when an `active` account exists. Pending or failed accounts show "Finish Sign-In" or "Needs Sign-In" and reconnect.
4. Search over name, slug, description and category. No match: empty Section whose header reads "No Results for "query"".
5. Tapping a row pushes the app page: logo, name, description, **tool summary** (`connectors.tools`: "12 read, 9 write", loaded lazily, failure hides it), and a **Connect** button. Connect calls `connectors.connect`, opens `connect_url` in `webAuthenticationSession` (the #184 precedent: the vendor page ends on a page Crew can't claim, the user closes it), and the page shows "Waiting for sign-in..." with Cancel while polling. `connected`: the sheet shows a check and Done, the list reloads. `failed`, `expired`: red detail text and Try Again (`reconnect: true` with the same `connection_id`).
6. Footer on the app page: "Connections follow your Hermes account and are shared by every bot. Each bot can turn hosted apps on or off in its inspector." Never says "Ada".
7. **Loading:** spinner. **Couldn't load:** "Couldn't load apps." with Try Again (catalog or list failed). **Unavailable** (`available: false` or 4031): a Section header text "Hosted apps aren't available on this server." with the portal reason when given, and only Custom Connection below. **Signed out of Nous** (4032): "Sign in to Nous in Hermes Desktop to connect apps." (Crew has no Nous sign-in). **Offline:** the sheet's Add buttons disable, last list stays.
8. **Long content:** names one line, descriptions two, the sheet's own width. Light and dark: system Form styling; logo tiles sit on a white rounded tile with a hairline so dark mode logos stay legible (Composio logos are drawn for light backgrounds).
9. **Logos:** tile loads `logo_url` (https only, host not checked, since the server owns the URL), placeholder and failure are today's monogram tile, so a missing logo and a slow load look like the old rows. Cache: `URLCache.shared` honours the `immutable` 5-day header, no custom disk cache. The decoded image is memoized per slug for the life of the sheet. This replaces #346's "no third-party logos are bundled" rule: the logos are fetched from the server's `logo_url` at runtime, never bundled, never fetched by Crew without an open Add Connection or Connections view, and the URL is used as given.

## Inspector Connections section

Hosted Apps part, above the MCP servers, only when `available`:

- **Hosted Apps** switch for this bot (`tools.connectors.enabled`, saved with the `PUT /api/config?profile=` raw-read splice used by #330; footer "Applies to new chats."). Off hides the connected-app rows and says "Hosted apps are off for Ada."
- One row per **connected** app (logo, name, account alias or "1 account", status line): trailing a status Sign In or Reconnect button when not `active`; row opens the Connection page. No per-app switch here, because a per-app switch cannot be per bot (see above). The per-app policy switch lives on the Connection page and is worded account-wide ("Allow Agents to Use Gmail", footer "Applies to every bot on this account").
- **Add Connection...** unchanged position; the "Connections" empty state stays "Ada has no connections." when there are no config servers and no connected apps.
- Remove for a hosted app is Disconnect (below), never in the row's swipe.

## Connection page (hosted app)

Header logo and name; Details: status (Connected, Needs Sign-In with `status_reason`, Expired, Revoked, Failed), each account (alias or label; `connection_id` never shown), **Tools** grouped by facet with switches (`policy.set {type: "tools", disabled_tools}`, account-wide, footer says so), **Rename** (`accounts.rename`, alias `[a-z0-9][a-z0-9-]{0,31}`, `ALIAS_TAKEN` shown inline), **Reconnect**, and **Disconnect...** with a confirmation: "Disconnect Gmail? Every bot on this account loses Gmail, not only Ada." Destructive button, then `accounts.remove` and the list reloads. Writes use `expected_revision` from the last `policy.get`; `POLICY_CONFLICT` rereads and retries once, then shows "Settings changed elsewhere. Try again.". The Connection page's MCP edit, Add to Other Bots and Apply to Open Chat controls don't appear for hosted apps.

## Custom Connection, the old gallery and extras

- Custom Connection and every existing config-server flow (#184, #324, #326, #205) stay unchanged on `/api/mcp`.
- The dead catalog path goes: `GET /api/mcp/catalog`, `POST /api/mcp/catalog/install`, the catalog request code in `MCP.swift`, the `connectionLooks` overlay (display names and symbols for names that no longer arrive) and the `catalog.v0.23.1.json` fixture's test. Rows of existing config servers named like overlay keys fall back to their configured name with a monogram, per PLAN.md's "shows exactly as configured" rule; nothing in a bot's config changes.
- The overlay's three extras that the hosted catalog doesn't have (GitHub token, Zapier, Granola) stay as **Other Ways to Connect** rows under Custom Connection, with their existing detail pages and writes. Their SF Symbol tiles stay (no logos). Everything else the extras covered (Slack, Linear, Jira, Asana, Box...) now comes hosted.
- A user who already added Linear through the old gallery sees it twice (config server and hosted app). Not merged; a one-line footer on the hosted page says "A Linear connection you added by hand stays separate."

## New Bot Advanced and Add to Other Bots

- New Bot's Connections list copies config servers only. A new bot shares the account, so hosted apps need no copying; the section footer says "Connected apps are available to every bot." and the default is `tools.connectors.enabled` true (nothing sent). A "Hosted Apps" switch there is not built (D5).
- Add to Other Bots stays for config servers. For hosted apps the Connection page offers nothing, because the account is already shared.

## States checklist

Empty (no connected apps, no servers), loading, error with retry, unavailable, signed out of Nous, offline (reads stay, writes disabled), long names and `status_reason`, Dynamic Type (tiles stay 28 pt), VoiceOver (logo hidden, row reads name, description, state), light and dark, iPhone and Mac. A connect left waiting when the sheet closes: Cancel on the page just stops polling (the portal link expires at the deadline); reopening shows the app's real state.

## Layered build order

1. **Logo spike.** A private iOS simulator test that decodes one recorded SVG as `UIImage` / `Image`; if it fails, D1 picks the fallback. No product code.
2. **Types and store.** `HostedConnectors` store over `Gateway.call` (`catalog`, `list`, `accounts`, `policy.get`, `tools`), decoding the fixtures. Replaces nothing yet. Unit tests on the fixtures: grouping, Popular, search, status mapping, unavailable.
3. **Add Connection sheet** reads the store; old gallery code and the `/api/mcp/catalog` calls deleted, extras moved under Custom Connection. Logos with monogram fallback. Renders.
4. **Connect** (`connectors.connect`, `operation.status`, web sign-in, polling, reconnect). The owner does the one real connect on crew-test or a bot of their choosing.
5. **Inspector Hosted Apps part** (`tools.connectors.enabled` switch, connected rows) and the hosted Connection page (status, tools, Rename, Disconnect, policy switches).
6. **PLAN.md and flow cleanup:** the PLAN.md Decisions line (below), `connection-gallery.md` marked superseded, `connect-account.md` D1 and D7 edited for hosted apps.

## PLAN.md line this PR adds

"Hosted connections (spec `docs/flows/hosted-connections.md`): Add Connection lists Nous' hosted catalog (`connectors.catalog`, `connectors.list`) in the server's categories, with each app's logo loaded at runtime from the catalog's `logo_url` (SVG, never bundled), replacing #346's 'no third-party logos bundled' rule and the dead `/api/mcp/catalog` gallery. Connections and their policy belong to the Nous account, shared by every bot; a bot's own switch is `tools.connectors.enabled`. Custom Connection stays per bot on `/api/mcp`."

## Verification plan

- Unit tests replay `Tests/fixtures/connectors`: catalog decode and grouping, logo URL use and monogram fallback, list and status mapping, `available: false` and error-reason copy (hand-made fixtures labelled as such, since the real answers are `available: true`), policy composition (`expected_revision`, conflict retry), operation state machine from source-shaped frames. Each shown failing without the change.
- Read-only probes on crew-test (`Tests/connection_probe/run.sh connectors`): re-record on a Hermes upgrade. Agents never call `connectors.connect`, `policy.set`, `accounts.rename` or `accounts.remove`: they are account-wide and would change every bot. The `tools.connectors.enabled` write is a per-profile config edit and may be probed on a throwaway `crew-test-*` bot.
- The owner performs one real connect, a policy toggle and a disconnect on a low-stakes app (a Google Tasks or Notion account) after layer 5, and records the connect operation frames with a one-off probe (`op_id`, `connect_url` host only, state sequence) into fixtures; until then the connect state machine is built from source and flagged unverified. The same session confirms an app connected on one bot is usable in a new chat of another, and that policy off refuses the call.
- Renders (iPhone and Mac, light and dark) for the new Add Connection sheet, app page, inspector Connections with a Hosted Apps part, hosted Connection page. iOS UI test for the sheet staying open 3 s (existing `InspectorUITests` pattern) and Mac offscreen layout probe unchanged (no layout change).

## Open decisions (recommendation first)

- **D1. SVG logos on iOS.** Recommend: spike (layer 1); if `UIImage` decodes SVG on iOS 27, use it behind a small `AsyncImage`-style loader. If not, ship monograms on iOS and logos on Mac only, and record a known limitation (PLAN.md: no WebView or UIKit reach-ins for a platform gap).
- **D2. Per-bot per-app switch.** The agreed direction asked for one; the source shows it is account-wide. Recommend: this spec's split (per-bot master switch `tools.connectors.enabled`, per-app policy on the Connection page worded account-wide). Alternative: drop the policy switches entirely and show connected apps read-only. Needs the owner's call.
- **D3. Category source.** Recommend: the server's `category` plus a Popular section from list order; no Crew taxonomy to maintain. Cost: a category Crew would name differently still shows as Hermes names it.
- **D4. Nous sign-in.** Recommend: Crew shows the reason and points to Hermes Desktop; no Nous login flow in Crew (out of Bot Mode).
- **D5. New Bot gets a Hosted Apps switch.** Recommend: no, until someone asks; the inspector switch covers it.
- **D6. Duplicates with hand-added servers.** Recommend: show both, with the footer (above); no migration of existing config servers.
- **D7. #404 and #325.** Recommend: close #325 as covered for the hosted apps (Slack, Box, Asana, Jira), narrow #404 to apps the hosted catalog lacks, and mark `connect-account.md` accordingly in layer 6.
- **D8. Release gate.** Recommend: layers 2 to 3 ship together (a working catalog replaces an empty one) but not tagged until layer 4 lets a user connect; batch releases apply.
