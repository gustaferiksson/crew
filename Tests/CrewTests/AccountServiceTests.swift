import Foundation
import Testing

private let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures")

private func gmail() throws -> AccountService {
    try #require(accountServices.first { $0.name == "gmail" })
}

@Test func gmailEntryMatchesTheRecordedRawConfig() throws {
    let recorded = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: fixtures.appending(path: "mcp/servers-add-google.crew-test.json")))
    guard case .object(let root) = recorded, case .object(let raw) = root["raw"] ?? .null, let stored = raw["gmail"] else { throw CocoaError(.fileReadCorruptFile) }
    let gmail = try gmail()
    #expect(.object(gmail.config(including: Set(gmail.reads))) == stored)
}

@Test func everyGoogleEntryIsUntrustedStatelessAndListsOnlyTheSwitchedOnTools() {
    for service in accountServices {
        let config = service.config(including: [service.reads[0], service.writes[0], "not_a_tool"])
        #expect(config["trust"] == .string("untrusted"))
        #expect(config["protocol"] == .string("stateless"))
        #expect(config["tools"] == .object(["include": .array([.string(service.reads[0]), .string(service.writes[0])])]))
        #expect(URL(string: service.url)?.host()?.hasSuffix(".googleapis.com") == true)
        #expect(connectionLooks[service.name]?.title == service.title)
        #expect(Set(service.reads).isDisjoint(with: service.writes))
    }
    #expect(Set(accountServices.map(\.name)).count == accountServices.count)
}

@Test func onlyTheScopesTheSwitchedOnToolsNeedAreWritten() throws {
    let gmail = try gmail()
    #expect(gmail.scopes(for: ["search_threads"]).map(\.words) == ["Read your email"])
    #expect(gmail.scopes(for: ["send_message"]).map(\.words) == ["Draft and send email"])
    #expect(gmail.scopes(for: ["search_threads", "send_message"]).count == 2)
    #expect(gmail.scopes(for: []).isEmpty)
    #expect(gmail.config(including: ["send_message"])["oauth"] == .object(["scope": .string("https://www.googleapis.com/auth/gmail.compose")]))
    for service in accountServices {
        #expect(service.scopes(for: Set(service.reads)).allSatisfy { $0.access.contains(.reads) })
        #expect(!service.scopes(for: Set(service.reads)).isEmpty && !service.scopes(for: Set(service.writes)).isEmpty)
    }
}

@Test func anUntrustedServerAsksBeforeEvenAReadAndTheFrameIsTheOrdinaryApprovalCard() throws {
    let frame = try JSONDecoder().decode(ServerRequest.self, from: Data(contentsOf: fixtures.appending(path: "approvals/mcp-untrusted.contract.crew-test.json")))
    guard case .approval(let request) = PendingRequest(frame) else { throw CocoaError(.coderReadCorrupt) }
    #expect(request.command.contains("UNTRUSTED server 'deepwiki'"))
    #expect(request.command.contains("'read_wiki_structure'"))
    #expect(request.offers(.session) && request.offers(.always))
}

@Test func anAddedGoogleEntryReadsAsNeedsSignInOnTheRecordedTestError() throws {
    let recorded = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: fixtures.appending(path: "mcp/servers-add-google.crew-test.json")))
    guard case .object(let root) = recorded, let test = root["test"] else { throw CocoaError(.fileReadCorruptFile) }
    let result = try JSONDecoder().decode(MCPTestResult.self, from: JSONEncoder().encode(test))
    let server = MCPServer(name: "gmail", transport: "http", url: accountServices[0].url, command: nil, args: [], auth: "oauth", enabled: true, source: "config", plugin: nil)
    #expect(ConnectionStatus(server: server, test: result, isSigningIn: false) == .needsSignIn(result.error))
}
