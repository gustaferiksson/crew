import Foundation
import Synchronization
import Testing
import UserNotifications

nonisolated private final class PushStub: URLProtocol {
    static let requests = Mutex<[String]>([])
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PushStub.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        let host = url.host() ?? ""
        Self.requests.withLock { $0.append("\(request.httpMethod ?? "") \(host)\(url.path())") }
        let status = host.hasPrefix("plain") ? 404 : 200
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(#"{"install_id":"push-\#(host)","apns_configured":true}"#.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite(.serialized) @MainActor struct ServerPushTests {
    private let defaults: UserDefaults
    private let push: PushCenter

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "crew-tests-push"))
        defaults.removePersistentDomain(forName: "crew-tests-push")
        push = PushCenter(fixture: [:], defaults: defaults)
        push.received(token: Data([0xab]))
    }

    private func server(_ key: String?, host: String) throws -> Server {
        let connection = Connection(fixture: .connected, server: try #require(URL(string: "https://\(host)")), urlSession: PushStub.session)
        return Server(fixture: connection, key: key, bots: BotStore(fixture: [], statuses: [:]))
    }

    private func route(from installID: String?, kind: String = "reply", room: String? = nil) -> PushRoute? {
        PushRoute(userInfo: ["crew": ["profile": "default", "kind": kind, "install_id": installID, "room_id": room].compactMapValues(\.self)]).flatMap(push.located)
    }

    @Test func aPushOpensTheBotOnTheServerThatSentIt() async throws {
        try await push.register(on: server(nil, host: "vps.\(UUID().uuidString)"))
        let mini = try server("mini", host: "mini.\(UUID().uuidString)")
        await push.register(on: mini)

        #expect(route(from: defaults.string(forKey: "pushInstallID"))?.selectionID == "default")
        let sent = try #require(route(from: "push-\(mini.name)", kind: "payment"))
        #expect(sent.selectionID == "default@mini")
        #expect(sent.server == "mini")
        #expect(sent.profile == "default")
        #expect(route(from: "push-\(mini.name)", room: "r1")?.selectionID == "group:r1")
        #expect(route(from: "someone-else") == nil)
    }

    @Test func aRegistrationFromBeforeSeveralServersIsTheFirstServers() {
        defaults.set("old", forKey: "pushInstallID")

        #expect(route(from: "old")?.selectionID == "default")
        #expect(route(from: "someone-else") == nil)
        #expect(route(from: nil)?.selectionID == "default")
    }

    @Test func aPushBeforeAnyRegistrationStillOpensTheBot() {
        #expect(route(from: "not-stored-yet")?.selectionID == "default")
    }

    @Test func signingOutOfOneServerUnregistersOnlyThere() async throws {
        let first = try server(nil, host: "vps.\(UUID().uuidString)")
        let mini = try server("mini", host: "mini.\(UUID().uuidString)")
        await push.register(on: first)
        await push.register(on: mini)

        await push.unregister(on: mini)

        let deletes = PushStub.requests.withLock { $0.filter { $0.hasPrefix("DELETE") && ($0.contains(first.name) || $0.contains(mini.name)) } }
        #expect(deletes == ["DELETE \(mini.name)/api/plugins/crew-push/devices/ab"])
        #expect(push.state(of: first).isPushing)
        #expect(!push.state(of: mini).isPushing)
        #expect(route(from: "push-\(first.name)")?.selectionID == "default")
        #expect(route(from: "push-\(mini.name)") == nil)
        #expect(defaults.string(forKey: "pushRegisteredToken") == "ab")
    }

    @Test func aNewTokenReplacesTheOldOneOnEachServer() async throws {
        let first = try server(nil, host: "vps.\(UUID().uuidString)")
        let mini = try server("mini", host: "mini.\(UUID().uuidString)")
        await push.register(on: first)
        await push.register(on: mini)
        push.received(token: Data([0xcd]))

        await push.register(on: first)
        await push.register(on: mini)

        let deletes = PushStub.requests.withLock { $0.filter { $0.hasPrefix("DELETE") && ($0.contains(first.name) || $0.contains(mini.name)) } }
        #expect(deletes == ["DELETE \(first.name)/api/plugins/crew-push/devices/ab", "DELETE \(mini.name)/api/plugins/crew-push/devices/ab"])
    }

    @Test func aServerWithoutThePluginDoesNotStopPushOnTheOther() async throws {
        let first = try server(nil, host: "vps.\(UUID().uuidString)")
        let plain = try server("plain", host: "plain.\(UUID().uuidString)")
        await push.register(on: first)
        await push.register(on: plain)
        let bot = try JSONDecoder().decode(Bot.self, from: Data(#"{"name":"default"}"#.utf8))

        await push.announceRead(of: bot, on: first)
        await push.announceRead(of: bot.on("plain"), on: plain)

        #expect(push.state(of: first).isPushing)
        #expect(push.state(of: plain).status == .notInstalled)
        let reads = PushStub.requests.withLock { $0.filter { $0.hasSuffix("/read") && ($0.contains(first.name) || $0.contains(plain.name)) } }
        #expect(reads == ["POST \(first.name)/api/plugins/crew-push/read"])
    }
}
