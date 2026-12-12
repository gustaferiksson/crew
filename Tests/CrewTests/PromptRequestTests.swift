import Foundation
import Testing

private let approvals = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/approvals")
private let runtime = RuntimeSessionID(rawValue: "rt-7f3a91c2")
private let vera = Bot(name: "vera", displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: nil, meta: BotMeta())

private func recorded(_ name: String) throws -> Data {
    try Data(contentsOf: approvals.appending(path: name))
}

private func approvalEvent() throws -> GatewayEvent {
    try JSONDecoder().decode(GatewayEvent.self, from: recorded("approval.request.event.crew-test.v1.0.0.json"))
}

@Test func anApprovalRequestEventOnHermes1ShowsAsTheApprovalCard() throws {
    let event = try approvalEvent()
    let request = try #require(ServerRequest(prompt: event.payload, in: runtime))
    guard case .approval(let approval) = PendingRequest(request) else { throw CocoaError(.coderReadCorrupt) }
    #expect(request.id == approval.requestID && request.sessionID == runtime)
    #expect(approval.subject == .command && approval.command.hasPrefix("MCP tool 'read_wiki_structure' on UNTRUSTED server 'deepwiki'"))
    #expect(approval.offers(.once) && approval.offers(.deny) && !approval.offers(.session) && !approval.offers(.always))
}

@Test @MainActor func theChatOpensTheCardOnTheRequestEventAndClosesItOnSettled() throws {
    let session = ChatSession(fixture: vera, transcript: Transcript(), todos: [], runtime: runtime)
    let event = try approvalEvent()
    session.apply(event)
    guard case .approval(let approval) = session.request else { throw CocoaError(.coderReadCorrupt) }
    let settled = try JSONDecoder().decode(GatewayEvent.self, from: Data(#"{"type":"approval.settled","session_id":"rt-7f3a91c2","seq":91,"payload":{"prompt_id":"\#(approval.id)","execution_generation":16}}"#.utf8))
    session.apply(settled)
    #expect(session.request == nil)
}

@Test func anApprovalStillOpenInTheResumeSnapshotIsRestored() throws {
    let snapshot = try JSONDecoder().decode(LiveSnapshot.self, from: recorded("resume.prompts.vera-shaped.v1.0.0.json"))
    let request = try #require(snapshot.requests.first)
    guard case .approval(let approval) = PendingRequest(request) else { throw CocoaError(.coderReadCorrupt) }
    #expect(snapshot.requests.count == 1 && request.sessionID == snapshot.sessionID)
    #expect(approval.command.hasPrefix("MCP tool 'update_event' on UNTRUSTED server 'calendar'"))
    #expect(approval.offers(.once) && approval.offers(.deny))
}

@Test func aClarifyPromptBecomesASingleQuestion() throws {
    let prompt = try JSONDecoder().decode(JSONValue.self, from: Data(#"{"kind":"clarify","prompt_id":"c1","execution_generation":3,"question":"Which calendar?","choices":["Home","Work"],"multi_select":false}"#.utf8))
    let request = try #require(ServerRequest(prompt: prompt, in: runtime))
    guard case .question(let question) = PendingRequest(request) else { throw CocoaError(.coderReadCorrupt) }
    #expect(question.id == "c1" && question.questions.map(\.text) == ["Which calendar?"] && question.questions.first?.choices == ["Home", "Work"])
}
