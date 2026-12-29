# Several servers (#122)

Crew can be signed in to more than one Hermes server, for example a VPS and a Mac mini at home, and shows all their bots in one app. This follows Hermes Desktop, where Bot Mode lists the bots of every registered gateway and the client does the joining: no Hermes verb merges rosters.

With one server the only addition is Add Server in the account settings: no server name, picker or section appears anywhere.

## Model

- **A server is a bundle** (`Server`): its own `Connection` (session, cookies, socket), `BotStore`, `ChatSessions` and `GroupStore`. Existing screens read those from the environment, so a chat or inspector works unchanged once it gets its own server's bundle.
- **Which server is which** is the Hermes `install_id`, not the address. Signing in to one that is already there is refused as already added.
- **Bot identity:** the first server's bots keep today's id (the profile name), an added server's bots get `<profile>@<install_id>`. Drafts, pins, card state, widgets and restored Mac windows therefore stay valid with no migration. Calls to Hermes always send the profile name, never the id.
- **Files:** the first server keeps every path and the Keychain account it has today. An added server writes under `servers/<install_id>/` and its own Keychain account. Signing out of one server never touches another's.
- **The app group's bot list** (`voice-bots.json`, read by the share sheet, Siri, voice and widgets) holds the bots of every server, and each server replaces only its own.
- **Pins, sections, hidden and read state** already live in each server's own `ui_meta`, so they need no work.

## Surfaces

| Surface | With several servers |
|---|---|
| Bot list, strip, search | Bots and rooms of every server. One list, as Messages merges its lines, with the server's name after a bot's name only when two bots share a name. |
| Same name on two servers | The server's name tells them apart wherever the bot is named outside its chat. |
| New Bot, New Room | Choose the server first. A room only offers that server's bots. |
| Chat, inspector, routines, passwords, payments | Unchanged, on the bot's own server. |
| Settings | One page: the servers with their state, Add Server with an optional name, and sign out per server. |
| Push | Registered with each server that has crew-push. A tap, reply, approval or Deny goes to the server that sent it, matched on the push's `install_id`. |
| Share, Siri, voice, widgets | Offer every server's bots and send to the right one. |

## States

- **One server unreachable:** its last known rows stay, marked as unreachable, and the connection pill names the server. The other servers work normally.
- **Session expired on one server:** only that server asks for sign in.
- **No bots on a server:** the server still shows in Settings; the bot list shows nothing for it.
- **Signed out of the last server:** the sign-in screen, as today.

## Not included

- **Bots messaging bots on another server.** Hermes does this between the servers with `hermes peer add`, with no client involved. Desktop also has a client relay, but it keeps one roster per server that the last client overwrites, so Crew and Desktop would undo each other.
- **Rooms with bots from two servers.** Hermes needs HTTPS between the servers, extra setup on the lending one and access that expires. A room belongs to one server in Crew.

## Order of work

1. A `Server` bundle with its own session account, files and background tasks. No visible change.
2. Bot ids for added servers, with Hermes calls sending the profile name. `Servers` holds every signed-in server and finds the one a chat belongs to.
3. Push routed per server, payments' Deny included.
4. Share, Siri, voice and widgets.
5. Add Server and the combined bot list. Until this ships a second server cannot be added.
