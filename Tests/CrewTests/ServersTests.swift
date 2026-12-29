import Foundation
import Testing

@MainActor struct ServersTests {
    private func server(_ key: String?) throws -> Server {
        let root = URL.temporaryDirectory.appending(path: "servers-\(UUID().uuidString)")
        let server = Server(
            fixture: Connection(fixture: .connected, server: try #require(URL(string: "https://hermes.example.com")), installID: key ?? "first"),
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
        #expect(servers.owner(of: "default@gone") == nil)
    }

    @Test func theListMixesServersByRecencyAndKeepsEachServersPinOrder() throws {
        func store(_ key: String?, _ rows: String) throws -> Server {
            let server = try server(key)
            server.bots.apply(roster: try JSONDecoder().decode([Bot].self, from: Data(rows.utf8)))
            return server
        }
        let servers = Servers(fixture: [
            try store(nil, #"[{"name":"a","ui_meta":{"hermes-bots":{"pinned":true,"pinOrder":1}}},{"name":"b","ui_meta":{"hermes-bots":{"pinned":true,"pinOrder":0}}},{"name":"old","canonical_session":{"id":"1","resolved_id":"1","last_active":100}},{"name":"new","canonical_session":{"id":"2","resolved_id":"2","last_active":300}}]"#),
            try store("mini", #"[{"name":"c","ui_meta":{"hermes-bots":{"pinned":true,"pinOrder":0}}},{"name":"mid","canonical_session":{"id":"3","resolved_id":"3","last_active":200}}]"#),
        ])

        #expect(servers.list.favourites.map(\.id) == ["b", "a", "c@mini"])
        #expect(servers.list.sections.flatMap(\.bots).map(\.id) == ["new", "mid@mini", "old"])
    }

    @Test func theServersNameShowsOnlyWhenTwoServersShareABotName() throws {
        let alone = Servers(fixture: [try server(nil)])
        let both = Servers(fixture: [try server(nil), try server("mini")])
        let bot = try #require(both.all[1].bots.bots.first)

        #expect(alone.distinguishingName(for: try #require(alone.list.bots.first)) == nil)
        #expect(both.distinguishingName(for: bot) == "hermes.example.com")

        both.all[0].bots.apply(roster: try JSONDecoder().decode([Bot].self, from: Data(#"[{"name":"scout"}]"#.utf8)))
        #expect(both.distinguishingName(for: bot) == nil)
    }

    @Test(arguments: [("mini", nil), ("first", 1), ("other", 0), ("other", 1)] as [(String, Int?)])
    func signingInNeverPutsAServerWhereAnotherBelongs(installID: String, slot: Int?) async throws {
        let servers = Servers(fixture: [try server(nil), try server("mini")])
        let session = StoredSession(server: try #require(URL(string: "https://hermes.example.com")), installID: installID, cookies: [])

        await #expect {
            try await servers.accept(session, as: slot.map { servers.all[$0] })
        } throws: { error in
            if case HermesError.unsupported = error { true } else { false }
        }
        #expect(servers.all.map(\.connection.identity?.installID) == ["first", "mini"])
    }

    @Test func aSessionSavedBeforeServersHadNamesStillLoads() throws {
        let saved = Data(#"{"server":"https://hermes.example.com","installID":"first","cookies":[]}"#.utf8)
        let session = try JSONDecoder().decode(StoredSession.self, from: saved)

        #expect(session.installID == "first")
        #expect(session.name == nil)
    }
}
