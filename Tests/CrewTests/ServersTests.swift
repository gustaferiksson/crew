import Foundation
import Testing

@MainActor struct ServersTests {
    private func server(_ key: String?) throws -> Server {
        let root = URL.temporaryDirectory.appending(path: "servers-\(UUID().uuidString)")
        let server = Server(
            fixture: Connection(fixture: .connected, server: try #require(URL(string: "https://hermes.example.com"))),
            key: key,
            bots: BotStore(files: ServerFiles(server: key, support: root, caches: root)),
            groups: GroupStore(fixture: [try JSONDecoder().decode(Room.self, from: Data(#"{"room_id":"room-\#(key ?? "first")","name":"Room","members":[],"created_at":0,"updated_at":0}"#.utf8))])
        )
        server.bots.apply(roster: try JSONDecoder().decode([Bot].self, from: Data(#"[{"name":"default"}]"#.utf8)))
        return server
    }

    @Test func theSameProfileOnTwoServersIsTwoBots() throws {
        let servers = Servers(fixture: [try server(nil), try server("mini")])

        #expect(servers.all.flatMap(\.bots.bots).map(\.id) == ["default", "default@mini"])
        #expect(servers.all.flatMap(\.bots.bots).map(\.name) == ["default", "default"])
    }

    @Test func aChatOpensOnTheServerItBelongsTo() throws {
        let servers = Servers(fixture: [try server(nil), try server("mini")])

        #expect(servers.server(of: "default").key == nil)
        #expect(servers.server(of: "default@mini").key == "mini")
        #expect(servers.server(of: "group:room-mini").key == "mini")
        #expect(servers.server(of: "group:room-first").key == nil)
        #expect(servers.server(of: "gone").key == nil)
    }
}
