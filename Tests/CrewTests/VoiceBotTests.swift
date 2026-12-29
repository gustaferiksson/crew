import Foundation
import Testing

private func bot(_ name: String, active: TimeInterval?, hidden: Bool = false, on server: String? = nil, named serverName: String? = nil) -> VoiceBot {
    VoiceBot(name: name, title: name.capitalized, session: nil, lastActive: active.map(Date.init(timeIntervalSince1970:)), shape: "blob", color: "#8b5cf6", expression: nil, hidden: hidden, server: server, serverName: serverName)
}

@Test func theLiveActivityLinkOpensThatBotsChat() throws {
    let route = try #require(PushRoute(url: bot("crew-test", active: nil).chatURL))
    #expect(route.profile == "crew-test")
    #expect(route.kind == nil)
    #expect(PushRoute(url: URL(string: "crew://settings/crew-test")!) == nil)
    #expect(PushRoute(url: URL(string: "https://chat/crew-test")!) == nil)
    #expect(PushRoute(url: URL(string: "crew://chat")!) == nil)
}

@Test func theControlsBotWinsEvenWhenHidden() {
    let bots = [bot("vera", active: 300), bot("scout", active: 100, hidden: true)]
    #expect(VoiceBot.choose("scout", from: bots)?.name == "scout")
}

@Test func withoutAChoiceTheMostRecentListedBotIsUsed() {
    let bots = [bot("scout", active: 100), bot("ghost", active: 900, hidden: true), bot("vera", active: 300), bot("new", active: nil)]
    #expect(VoiceBot.choose(nil, from: bots)?.name == "vera")
}

@Test func aDeletedChoiceFallsBackToTheMostRecentBot() {
    #expect(VoiceBot.choose("gone", from: [bot("scout", active: 100), bot("vera", active: 300)])?.name == "vera")
}

@Test func noListedBotsMeansNoTarget() {
    #expect(VoiceBot.choose(nil, from: [bot("ghost", active: 900, hidden: true)]) == nil)
    #expect(VoiceBot.choose(nil, from: []) == nil)
}

@Test func theLinkToABotOnAnAddedServerOpensThatServersChat() throws {
    let route = try #require(PushRoute(url: bot("crew-test", active: nil, on: "mini").chatURL))
    #expect(route.selectionID == "crew-test@mini")
}

@Test func aSignedOutServersBotIsNotReplacedByOneOnAnotherServer() {
    let bots = [bot("vera", active: 300), bot("scout", active: 100)]
    #expect(VoiceBot.choose("vera@mini", from: bots) == nil)
    #expect(VoiceBot.choose("vera", from: [bot("vera", active: 300, on: "mini")]) == nil)
    #expect(VoiceBot.choose("gone@mini", from: bots + [bot("ada", active: 50, on: "mini")])?.id == "ada@mini")
}

@MainActor struct SharedVoiceBotsTests {
    private let url = URL.temporaryDirectory.appending(path: "voice-\(UUID().uuidString)/voice-bots.json")

    @Test func theFileOfTheCurrentReleaseStillReads() throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(##"[{"name":"default","title":"Hermes","session":"s1","lastActive":1767000000,"shape":"squircle","color":"#8b5cf6","hidden":false}]"##.utf8).write(to: url)

        let saved = try #require(VoiceBot.cached(at: url).first)
        #expect(saved.id == "default")
        #expect(saved.label == "Hermes")
        #expect(saved.lastActive == Date(timeIntervalSince1970: 1_767_000_000))
        #expect(saved.chatURL.absoluteString == "crew://chat/default")
    }

    @Test func eachServerReplacesOnlyItsOwnBots() {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        #expect(VoiceBot.save([bot("vera", active: 1, on: "mini")], of: "mini", to: url))
        #expect(VoiceBot.save([bot("vera", active: 2), bot("scout", active: 3)], of: nil, to: url))
        #expect(VoiceBot.cached(at: url).map(\.id) == ["vera", "scout", "vera@mini"])

        #expect(VoiceBot.save([bot("vera", active: 2)], of: nil, to: url))
        #expect(VoiceBot.cached(at: url).map(\.id) == ["vera", "vera@mini"])

        #expect(VoiceBot.save([], of: "mini", to: url))
        #expect(VoiceBot.cached(at: url).map(\.id) == ["vera"])
    }

    @Test func theServerIsNamedOnlyWhenTwoShownBotsShareAName() {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        _ = VoiceBot.save([bot("hermes", active: 1, named: "VPS"), bot("scout", active: 1, named: "VPS"), bot("ada", active: 1, named: "VPS")], of: nil, to: url)
        #expect(VoiceBot.cached(at: url).map(\.label) == ["Hermes", "Scout", "Ada"])

        _ = VoiceBot.save([bot("hermes", active: 1, on: "mini", named: "Mac mini"), bot("ada", active: 1, hidden: true, on: "mini", named: "Mac mini")], of: "mini", to: url)
        #expect(VoiceBot.cached(at: url).filter { !$0.hidden }.map(\.label) == ["Hermes · VPS", "Scout", "Ada", "Hermes · Mac mini"])
    }

    @Test func anAddedServersBotsAreSharedWithTheirServerAndBareName() throws {
        let root = url.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = BotStore(files: ServerFiles(server: "mini", support: root, caches: root))
        store.apply(roster: try JSONDecoder().decode([Bot].self, from: Data(#"[{"name":"default"}]"#.utf8)))

        let shared = try #require(store.voiceBots(on: "Mac mini").first)
        #expect(shared.id == "default@mini")
        #expect(shared.name == "default")
        #expect(shared.title == "Hermes")
        #expect(shared.serverName == "Mac mini")
    }
}
