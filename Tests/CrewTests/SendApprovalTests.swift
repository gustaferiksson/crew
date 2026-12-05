import Foundation
import Synchronization
import Testing

private let approvals = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/approvals")

private func frame(_ name: String) throws -> ServerRequest {
    try JSONDecoder().decode(ServerRequest.self, from: Data(contentsOf: approvals.appending(path: name)))
}

private func shown(_ name: String, servers: Set<String>) throws -> ApprovalRequest {
    guard case .approval(let approval) = PendingRequest(try frame(name))?.showingSend(in: servers) else { throw CocoaError(.coderReadCorrupt) }
    return approval
}

private func command(tool: String = "reply", _ arguments: String?) -> String {
    "MCP tool '\(tool)' on UNTRUSTED server 'gmail' wants to run. x" + (arguments.map { "\n\nArguments:\n" + $0 } ?? "")
}

private let vera = Bot(name: "vera", displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: nil, meta: BotMeta())

nonisolated private final class ServersStub: URLProtocol {
    static let hits = Mutex<[String: Int]>([:])
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ServersStub.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        let host = url.host() ?? ""
        Self.hits.withLock { $0[host, default: 0] += 1 }
        let isDown = host == "down.test"
        let body = Data(#"{"servers":[{"name":"gmail","transport":"http","url":"https://gmail.example/mcp","args":[],"enabled":true,"source":"config"}]}"#.utf8)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: isDown ? 500 : 200, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: isDown ? Data() : body)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Test func aSendToolOnAnUntrustedServerInTheBotsListShowsAsTheEmail() throws {
    let request = try shown("mcp-untrusted-send.shaped.json", servers: ["gmail"])
    let send = try #require(request.send)
    #expect(send.recipients == [.init(label: "To", values: ["maja@example.com"]), .init(label: "Cc", values: ["anders@example.com"]), .init(label: "Bcc", values: [])])
    #expect(send.attachments == ["itinerary.pdf"])
    #expect(send.subject == "Lofoten itinerary")
    #expect(send.body == "Hi Maja,\n\nHere is the plan for the trip.\n\nBest,\nVera")
    #expect(send.others.isEmpty && !send.isCutShort)
    #expect(String(localized: send.title) == "Send email")
    #expect(request.offers(.once) && request.offers(.deny))
    #expect(!request.offers(.session) && !request.offers(.always))
}

@Test func aSendToolNeverOffersSessionOrAlwaysEvenWithoutTheServerList() throws {
    let request = try shown("mcp-untrusted-send.shaped.json", servers: ["github"])
    #expect(request.send == nil)
    #expect(!request.offers(.session) && !request.offers(.always))
    #expect(request.offers(.once) && request.offers(.deny))
}

@Test func aToolOutsideTheSendSetKeepsTheOrdinaryCardAndAllItsChoices() throws {
    let recorded = try shown("mcp-untrusted.contract.crew-test.json", servers: ["deepwiki"])
    #expect(recorded.send == nil && recorded.subject == .command)
    #expect(recorded.offers(.session) && recorded.offers(.always))
    let other = ApprovalRequest(id: "x", command: command(tool: "delete_message", #"{"id": "1"}"#), description: "", toolName: nil, choices: [.once, .session, .always, .deny])
    #expect(SendApproval(command: other.command, servers: ["gmail"]) == nil)
    #expect(other.offers(.session) && other.offers(.always))
}

@Test func argumentsCutByHermesAreMarkedAndShownAsText() throws {
    let send = try #require(try shown("mcp-untrusted-send-cut.shaped.json", servers: ["gmail"]).send)
    #expect(send.isCutShort && send.recipients.isEmpty && send.body == nil)
    #expect(send.rawArguments?.hasSuffix("\n... [arguments truncated]") == true)
    let request = try shown("mcp-untrusted-send-cut.shaped.json", servers: ["gmail"])
    #expect(!request.offers(.session) && !request.offers(.always))
}

@Test func aMissingArgumentsSectionIsCutShortWithNothingToShow() throws {
    let send = try #require(SendApproval(command: command(nil), servers: ["gmail"]))
    #expect(send.isCutShort && send.recipients.isEmpty && send.rawArguments == nil && send.body == nil)
}

@Test func theTitleFollowsTheTool() throws {
    func title(_ tool: String) throws -> String {
        String(localized: try #require(SendApproval(command: command(tool: tool, "{}"), servers: ["gmail"])).title)
    }
    #expect(try title("reply") == "Reply")
    #expect(try title("forward") == "Forward")
    #expect(try title("create_draft") == "Save draft")
    #expect(try title("send_message") == "Send email")
    #expect(try title("update_draft") == "Update draft")
}

@Test func otherGatedGmailToolsKeepTheOrdinaryCard() {
    for tool in ["modify_thread_labels", "trash_message", "mark_spam", "create_filter"] {
        #expect(SendApproval(command: command(tool: tool, "{}"), servers: ["gmail"]) == nil)
    }
}

@Test func aReplyAllShowsItsTitleWithoutASubjectAndAlwaysShowsBcc() throws {
    let send = try #require(try shown("gmail-reply.shaped.json", servers: ["gmail"]).send)
    #expect(String(localized: send.title) == "Reply all")
    #expect(send.subject == nil && send.body == "Thanks, Friday works.")
    #expect(send.recipients == [.init(label: "Bcc", values: [])])
    #expect(send.others.isEmpty)
}

@Test func aForwardShowsItsForwardTextAndTheBccRecipient() throws {
    let send = try #require(try shown("gmail-forward.shaped.json", servers: ["gmail"]).send)
    #expect(send.body == "FYI, see below." && send.subject == nil)
    #expect(send.recipients == [.init(label: "To", values: ["anders@example.com"]), .init(label: "Bcc", values: ["archive@example.com"])])
}

@Test func anHTMLOnlyMessageShowsAsPlainText() throws {
    let send = try #require(try shown("gmail-html.shaped.json", servers: ["gmail"]).send)
    #expect(send.isHTML && send.body == "Hi Maja,\nSee you & Anders on Friday.")
}

@Test func aSavedDraftSendSaysItsContentIsNotShown() throws {
    let request = try shown("gmail-draft.shaped.json", servers: ["gmail"])
    let send = try #require(request.send)
    #expect(send.isSavedDraft && send.body == nil && send.others.isEmpty)
    #expect(String(localized: send.title) == "Send saved draft")
    #expect(!request.offers(.always))
}

@Test func attachmentsShowFilenamesAndNeverTheirContent() throws {
    let send = try #require(try shown("mcp-untrusted-send.shaped.json", servers: ["gmail"]).send)
    let everything = [send.subject, send.body].compactMap { $0 } + send.others.flatMap(\.values) + send.attachments
    #expect(!everything.joined().contains("JVBERi0"))
}

@Test func unknownArgumentNamesBecomeLabelledRows() throws {
    let send = try #require(SendApproval(command: command(#"{"thread_id": "t1", "text": "Thanks", "to": "a@b.c"}"#), servers: ["gmail"]))
    #expect(send.others == [.init(label: "thread_id", values: ["t1"])])
    #expect(send.body == "Thanks")
}

@Test func recipientsAndSubjectLoseDirectionAndInvisibleCharactersAndStayOnOneLine() throws {
    let arguments = #"{"to": "ma\#u{202E}ja@example.com, \#u{200B}bo@example.com;cy@example.com", "cc": ["x@example.com", "y@example.com", "z@example.com", "w@example.com"], "subject": "Hi\nthere\#u{2066}"}"#
    let send = try #require(SendApproval(command: command(arguments), servers: ["gmail"]))
    #expect(send.recipients[0].values == ["maja@example.com", "bo@example.com", "cy@example.com"])
    #expect(send.recipients[1].values.count == 4)
    #expect(send.subject == "Hi there")
}

@Test func theBodyKeepsItsInvisibleCharactersSoEmojiStayWhole() throws {
    let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
    let arguments = #"{"to": "a@b.c", "body": "Hej \#(family)\nHa det"}"#
    let send = try #require(SendApproval(command: command(arguments), servers: ["gmail"]))
    #expect(send.body == "Hej \(family)\nHa det")
}

@Test func aModelClarifyAndAPlainCommandNeverBecomeASendCard() {
    #expect(SendApproval(command: "gmail asks: Send this email?", servers: ["gmail"]) == nil)
    #expect(SendApproval(command: "MCP tool 'send_message' on server 'gmail' wants to run.", servers: ["gmail"]) == nil)
}

@Test func theBotListAndPushStayGenericForASendApproval() throws {
    #expect(WaitingKind(try frame("mcp-untrusted-send.shaped.json")) == .approval)
}

@Test @MainActor func theChatShowsTheSendCardOnlyOnceTheServerListIsKnown() async throws {
    let request = try frame("mcp-untrusted-send.shaped.json")
    let session = ChatSession(fixture: vera, transcript: Transcript(), todos: [], urlSession: ServersStub.session, requests: [request], server: URL(string: "https://up.test")!)
    guard case .approval(let before) = session.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(before.send == nil && !before.offers(.always))
    await session.loadMCPServers()
    guard case .approval(let after) = session.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(after.send != nil)
    #expect(ServersStub.hits.withLock { $0["up.test"] } == 1)
}

@Test @MainActor func aFailedServerListKeepsTheKnownSetAndTheGuard() async throws {
    let request = try frame("mcp-untrusted-send.shaped.json")
    let known = ChatSession(fixture: vera, transcript: Transcript(), todos: [], urlSession: ServersStub.session, requests: [request], mcpServers: ["gmail"], server: URL(string: "https://down.test")!)
    await known.loadMCPServers()
    #expect(known.mcpServers == ["gmail"])
    let unknown = ChatSession(fixture: vera, transcript: Transcript(), todos: [], urlSession: ServersStub.session, runtime: RuntimeSessionID(rawValue: "rt-7f3a91c2"), server: URL(string: "https://down.test")!)
    await unknown.receive(request)
    await unknown.loadMCPServers()
    guard case .approval(let shown) = unknown.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(unknown.mcpServers.isEmpty && shown.send == nil)
    #expect(!shown.offers(.session) && !shown.offers(.always))
}

@Test @MainActor func allowOnceAnswersOnceAndClosesTheCard() throws {
    let request = try frame("mcp-untrusted-send.shaped.json")
    let session = ChatSession(fixture: vera, transcript: Transcript(), todos: [], requests: [request], mcpServers: ["gmail"])
    session.respond(to: request.id, with: .once)
    #expect(session.request == nil)
    #expect(try JSONDecoder().decode([String: String].self, from: JSONEncoder().encode(ApprovalAnswer(.once))) == ["choice": "once"])
}
