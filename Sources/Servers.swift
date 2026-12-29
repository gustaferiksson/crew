import Foundation
import Observation

@Observable
final class Servers {
    private(set) var all: [Server]

    init() {
        let accounts = keychainAccounts()
        let added = accounts.filter { $0.hasPrefix("session.") }.sorted().map { Server(key: String($0.dropFirst("session.".count))) }
        all = accounts.contains("session") || added.isEmpty ? [Server()] + added : added
    }

    init(fixture servers: [Server]) {
        all = servers
    }

    var hasSeveral: Bool { all.count > 1 }

    var isSignedOut: Bool { !hasSeveral && all[0].connection.state == .signedOut }

    var rooms: [Room] { all.flatMap(\.groups.rooms) }

    var list: BotList {
        BotList(bots: all.flatMap(\.bots.bots), statuses: all.reduce(into: [:]) { $0.merge($1.bots.statuses) { first, _ in first } })
    }

    func owner(of chat: String) -> Server? {
        if let owner = all.first(where: { $0.groups.rooms.contains { $0.selectionID == chat } }) { return owner }

        let key = chat.split(separator: "@", maxSplits: 1).dropFirst().first.map(String.init)
        return all.first { $0.key == key }
    }

    func server(of chat: String) -> Server {
        owner(of: chat) ?? all[0]
    }

    func distinguishingName(for bot: Bot) -> String? {
        guard hasSeveral, all.contains(where: { $0.key != bot.server && $0.bots.bots.contains { $0.title == bot.title } }) else { return nil }
        return server(of: bot.id).name
    }

    func signIn(to address: String, username: String, password: String, name: String = "", as server: Server?) async throws {
        try await accept(authenticate(to: address, username: username, password: password), named: name, as: server)
    }

    func accept(_ session: StoredSession, named name: String = "", as server: Server?) async throws {
        var session = session
        if let other = all.first(where: { $0.id != server?.id && $0.connection.identity?.installID == session.installID }) {
            throw HermesError.unsupported(String(localized: "This server is already added as \(other.name)."))
        }
        if !name.isEmpty { session.name = name }

        guard let server else {
            try saveKeychain(JSONEncoder().encode(session), account: "session.\(session.installID)")
            all = (all + [Server(key: session.installID)]).sorted { ($0.key ?? "") < ($1.key ?? "") }
            return
        }
        let known = server.connection.identity
        let isSame = session.installID == (known?.installID ?? server.key)
        guard isSame || !hasSeveral else {
            throw HermesError.unsupported(String(localized: "This isn't the server Crew knows as \(server.name). Remove \(server.name) in the server settings, then add this one."))
        }
        if isSame { session.name = known?.name ?? session.name }
        if isSame || server.key == nil { return try server.connection.start(session) }

        await remove(server)
        try all[0].connection.start(session)
    }

    func remove(_ server: Server) async {
        await server.connection.signOut()
        server.bots.reset()
        server.chats.reset()
        server.groups.reset()
        if hasSeveral {
            all.removeAll { $0.id == server.id }
        } else if server.key != nil {
            all = [Server()]
        }
    }
}
