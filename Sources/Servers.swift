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

    func server(of chat: String) -> Server {
        if let owner = all.first(where: { $0.groups.rooms.contains { $0.selectionID == chat } }) { return owner }

        let key = chat.split(separator: "@", maxSplits: 1).dropFirst().first.map(String.init)
        return all.first { $0.key == key } ?? all[0]
    }
}
