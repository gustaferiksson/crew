import Foundation
import Testing

private let approvals = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/approvals")

private func frame(_ name: String) throws -> ServerRequest {
    try JSONDecoder().decode(ServerRequest.self, from: Data(contentsOf: approvals.appending(path: name)))
}

private func shown(_ name: String, servers: Set<String>) throws -> ApprovalRequest {
    guard case .approval(let approval) = PendingRequest(try frame(name))?.showingSend(in: servers) else { throw CocoaError(.coderReadCorrupt) }
    return approval
}

@Test func aSendToolOnAnUntrustedServerInTheBotsListShowsAsTheEmail() throws {
    let request = try shown("mcp-untrusted-send.shaped.json", servers: ["gmail"])
    let send = try #require(request.send)
    #expect(send.recipients == [.init(label: "To", value: "maja@example.com"), .init(label: "Cc", value: "anders@example.com")])
    #expect(send.subject == "Lofoten itinerary")
    #expect(send.body == "Hi Maja,\n\nHere is the plan for the trip.\n\nBest,\nVera")
    #expect(send.others.isEmpty && !send.isCutShort)
    #expect(request.offers(.once) && request.offers(.deny))
    #expect(!request.offers(.session) && !request.offers(.always))
}

@Test func aServerOutsideTheBotsListKeepsTheOrdinaryCard() throws {
    let request = try shown("mcp-untrusted-send.shaped.json", servers: ["github"])
    #expect(request.send == nil)
    #expect(request.offers(.session) && request.offers(.always))
}

@Test func theRecordedNonSendToolKeepsTheOrdinaryCard() throws {
    let request = try shown("mcp-untrusted.contract.crew-test.json", servers: ["deepwiki"])
    #expect(request.send == nil)
    #expect(request.subject == .command)
    #expect(request.offers(.always))
}

@Test func argumentsCutByHermesAreMarkedAndShownAsText() throws {
    let send = try #require(try shown("mcp-untrusted-send-cut.shaped.json", servers: ["gmail"]).send)
    #expect(send.isCutShort)
    #expect(send.rawArguments?.hasSuffix("[truncated]") == true)
    #expect(send.body == nil)
}

@Test func unknownArgumentNamesBecomeLabelledRows() throws {
    let command = "MCP tool 'reply' on UNTRUSTED server 'gmail' wants to run. x\n\nArguments:\n{\"thread_id\": \"t1\", \"text\": \"Thanks\", \"to\": \"a@b.c\"}"
    let send = try #require(SendApproval(command: command, servers: ["gmail"]))
    #expect(send.others == [.init(label: "thread_id", value: "t1")])
    #expect(send.body == "Thanks")
}

@Test func aModelClarifyAndAPlainCommandNeverBecomeASendCard() {
    #expect(SendApproval(command: "gmail asks: Send this email?", servers: ["gmail"]) == nil)
    #expect(SendApproval(command: "MCP tool 'send_message' on server 'gmail' wants to run.", servers: ["gmail"]) == nil)
}

@Test func theBotListAndPushStayGenericForASendApproval() throws {
    #expect(WaitingKind(try frame("mcp-untrusted-send.shaped.json")) == .approval)
}

@Test @MainActor func theChatShowsTheSendCardOnlyOnceTheServerListIsKnown() throws {
    let bot = Bot(name: "vera", displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: nil, meta: BotMeta())
    let request = try frame("mcp-untrusted-send.shaped.json")
    let plain = ChatSession(fixture: bot, transcript: Transcript(), todos: [], requests: [request])
    guard case .approval(let before) = plain.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(before.send == nil)
    let known = ChatSession(fixture: bot, transcript: Transcript(), todos: [], requests: [request], mcpServers: ["gmail"])
    guard case .approval(let after) = known.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(after.send != nil)
}
