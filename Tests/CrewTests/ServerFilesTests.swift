import Foundation
import Testing

@MainActor struct ServerFilesTests {
    private let root = URL.temporaryDirectory.appending(path: "server-files-\(UUID().uuidString)")

    private func roster(titled title: String) throws -> [Bot] {
        try JSONDecoder().decode([Bot].self, from: Data(#"[{"name":"default","display_name":"\#(title)"}]"#.utf8))
    }

    @Test func theFirstServerKeepsTheFilesCrewAlreadyWrites() {
        let files = ServerFiles(support: root, caches: root)

        #expect(files.roster == root.appending(path: "bots.json"))
        #expect(files.photos == root.appending(path: "avatars"))
        #expect(files.chats.lastPathComponent == "transcripts")
        #expect(files.feedsExtensions)
    }

    @Test func signingOutOfOneServerKeepsTheOthersBots() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let first = ServerFiles(support: root, caches: root)
        let added = ServerFiles(server: "mini", support: root, caches: root)
        let home = BotStore(files: first)
        let mini = BotStore(files: added)
        home.apply(roster: try roster(titled: "Home"))
        mini.apply(roster: try roster(titled: "Mini"))
        #expect(BotStore(files: first).bots.map(\.title) == ["Home"])
        #expect(BotStore(files: added).bots.map(\.title) == ["Mini"])

        mini.reset()

        #expect(BotStore(files: first).bots.map(\.title) == ["Home"])
        #expect(BotStore(files: added).bots.isEmpty)
    }
}
