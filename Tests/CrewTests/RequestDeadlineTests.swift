import Foundation
import Testing

private let approvals = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/approvals")
private let runtime = RuntimeSessionID(rawValue: "rt-7f3a91c2")
private let vera = Bot(name: "vera", displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: nil, meta: BotMeta())

private func recorded(_ name: String) throws -> Data {
    try Data(contentsOf: approvals.appending(path: name))
}

private func prompt(_ json: String) throws -> JSONValue {
    try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
}

private func seconds(until date: Date?) throws -> Double {
    try #require(date).timeIntervalSinceNow
}

@Test func aLiveRequestCountsItsTimeoutFromReceipt() throws {
    let event = try JSONDecoder().decode(GatewayEvent.self, from: recorded("clarify.request.event.crew-test.v1.0.7.json"))
    let request = try #require(ServerRequest(liveEvent: event.payload, in: runtime))
    #expect(abs(try seconds(until: request.endsAt) - 90) < 2)
}

@Test func aResumeEntryWithoutRemainingTimeHasNoEnd() throws {
    let snapshot = try JSONDecoder().decode(LiveSnapshot.self, from: recorded("resume.prompts.clarify.crew-test.v1.0.7.json"))
    let request = try #require(snapshot.requests.first)
    #expect(request.endsAt == nil)
}

@Test func aResumeEntryEndsWhenItsRemainingTimeRunsOut() throws {
    let request = try #require(ServerRequest(prompt: prompt(#"{"kind":"clarify","prompt_id":"c1","execution_generation":3,"question":"Which?","choices":["a"],"multi_select":false,"timeout_s":90,"remaining_s":41.5}"#), in: runtime))
    #expect(abs(try seconds(until: request.endsAt) - 41.5) < 2)
}

@Test func serverClockStampsDoNotMoveTheEnd() throws {
    let stamps = #""created_at":1000.0,"deadline_at":1090.0"#
    let request = try #require(ServerRequest(liveEvent: prompt(#"{"kind":"approval","prompt_id":"a1","execution_generation":3,"command":"ls","description":"","choices":["once","deny"],"timeout_s":300,\#(stamps)}"#), in: runtime))
    #expect(abs(try seconds(until: request.endsAt) - 300) < 2)
}

@Test @MainActor func aReconnectKeepsTheEndAlreadyHeldAndAStampedSnapshotReplacesIt() async throws {
    let session = ChatSession(fixture: vera, transcript: Transcript(), todos: [], runtime: runtime)
    let event = try JSONDecoder().decode(GatewayEvent.self, from: recorded("clarify.request.event.crew-test.v1.0.7.json"))
    session.apply(event)
    guard case .question(let opened) = session.request else { throw CocoaError(.coderReadCorrupt) }
    let held = try #require(opened.endsAt)

    let snapshot = try JSONDecoder().decode(LiveSnapshot.self, from: recorded("resume.prompts.clarify.crew-test.v1.0.7.json"))
    for request in snapshot.requests { await session.receive(request) }
    guard case .question(let reattached) = session.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(reattached.endsAt == held)

    let stamped = try #require(ServerRequest(prompt: prompt(#"{"kind":"clarify","prompt_id":"\#(opened.id)","execution_generation":26,"question":"Which?","choices":["a"],"multi_select":false,"timeout_s":90,"remaining_s":10}"#), in: runtime))
    await session.receive(stamped)
    guard case .question(let corrected) = session.request else { throw CocoaError(.coderReadCorrupt) }
    #expect(abs(try seconds(until: corrected.endsAt) - 10) < 2)
}

@Test func theLineReadsInWholeMinutesThenUnderAMinuteThenExpired() {
    let now = Date(timeIntervalSinceReferenceDate: 1000)
    func text(_ remaining: Double) -> String { RequestDeadline(endsAt: now.addingTimeInterval(remaining), now: now).text }
    #expect(text(300) == "Expires in 5 min")
    #expect(text(61) == "Expires in 2 min")
    #expect(text(60) == "Expires in under a minute")
    #expect(text(0) == "Expired")
    #expect(text(-5) == "Expired")
}

@Test func theLineRefreshesOnMinuteBoundariesAndAtTheEnd() {
    let now = Date(timeIntervalSinceReferenceDate: 1000)
    let end = now.addingTimeInterval(150)
    #expect(RequestDeadline.refreshDates(endsAt: end, from: now) == [now, end.addingTimeInterval(-120), end.addingTimeInterval(-60), end])
    #expect(RequestDeadline.refreshDates(endsAt: now.addingTimeInterval(-1), from: now) == [now])
}

@Test func theRecordedRefusalOfALateAnswerEndsThePromptWithoutAFailure() throws {
    let refusal = try JSONDecoder().decode([String: JSONValue].self, from: recorded("clarify.respond.late.refusal.crew-test.v1.0.7.json"))
    guard case .number(let code)? = refusal["code"], case .string(let message)? = refusal["message"] else { throw CocoaError(.coderReadCorrupt) }
    #expect(GatewayError.rpc(code: Int(code), message: message).endsPrompt)
    #expect(!GatewayError.rpc(code: -32601, message: "method not found").endsPrompt)
    #expect(!GatewayError.timedOut.endsPrompt)
}
