# Approval card

One card above the composer asks one question for every approval kind (PLAN.md Decisions, "Approval card"). Payment and email cards keep their own flows.

## Pending panel

- Glass panel (28 pt iOS, 22 pt Mac corners), 16 pt sides, 560 pt maximum, 8 pt above the composer. Source row (connection title or humanized server, Terminal for a shell command) with a borderless Details button trailing, then the question, then at most one proposal, date, location, recipients, note and option line each. No icons, dividers or inner surfaces.
- Question grammar: "Allow {actor} to {action}?". A create/add/update/edit/change/delete/remove tool on one singular noun reads "update an event"; an edit whose only non-ID field is a summary/title/name reads "rename an event" and shows the value after a secondary "New title"; execute/run plus an acronym reads "execute SQL"; anything else reads run “Sync batch”. A plain shell command reads "Allow {actor} to run this command?". Nothing usable reads "Crew can't show what {actor} requested." with Deny only.
- Actions: Deny (neutral) and Allow Once (prominent), equal width on iPhone, trailing on Mac. A leading ellipsis menu "More Choices" offers Allow for Session and Always Allow where the request offers them (never for an MCP trust gate), each behind a confirmation that repeats the command and names the scope.
- Review… replaces Allow Once and Details when the proposal is opaque ("{N} arguments"), the code is long, arguments the card cannot place would be hidden, or Hermes cut the arguments short. Deny stays.
- Accessibility sizes stack the buttons full width (primary, More Choices, Deny) and lift the line limits. Details has a 44 pt target on iPhone.

## Request Details sheet

Opened by Details or Review…, presented from the chat screen container on both platforms, never inline (the card sits in a `ViewThatFits`, so expanding it would swap branches and reset state). Scrolling column: question, full proposal and note, Settings (availability, notifications, default reminders), target ID before other IDs, every argument the card did not place as a monospaced key/value block, then tool and server with "Hermes marks this server as untrusted." for a trust gate. Deny and Allow Once stay in the bottom bar; Done dismisses without answering. A cut or unreadable request shows the received text inert with Deny only.

## Formatter rules

Keys match exactly, then by whole-word suffix (`start_time` is start). Code (query, sql, command, script, code) wins; then title, recipients, date, location, note. Dates use `ApprovalContentDates` in the device locale (all-day ends on its last day, "· All day"). Enum values read as words with the key prefix removed. IDs go to Details. Hermes boilerplate is dropped, supplied text is shown verbatim, hidden control characters are escaped in code and identifiers.

## Push (crew-push 0.9.0)

Subtitle "{Action} in {source}?" and one salient value as the body (SQL and commands send only the question), redacted before clipping to 60 and 140 characters, date line break kept. Tapping opens the chat; there are no notification buttons because the hook cannot tell which prompt is pending. Previews off or unknown content send "Needs approval".

## Not built yet

The settled receipt line under the Working row and keeping the prompt until Hermes acknowledges the answer (`ChatSession.answer` removes it first), More Choices behind Review… for the incomplete cases, moving the question into the scroll area when the header crowds out the proposal.
