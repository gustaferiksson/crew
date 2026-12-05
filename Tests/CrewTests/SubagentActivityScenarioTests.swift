import Foundation
import Testing

private let scenario = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/scenarios/subagent-activity")
private let session = StoredSessionID(rawValue: "20261101_183133_54935c")
private let vera = Bot(name: "crew-test", displayName: "Vera", description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: CanonicalSession(id: session, resolvedID: session, preview: nil, lastActive: .now, messageCount: 140), meta: BotMeta(), metaRevision: nil)

private func recorded<Value: Decodable>(_ name: String, as type: Value.Type, keys: JSONDecoder.KeyDecodingStrategy = .useDefaultKeys) throws -> Value {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = keys
    return try decoder.decode(type, from: Data(contentsOf: scenario.appending(path: name)))
}

private func events() throws -> [GatewayEvent] {
    try String(contentsOf: scenario.appending(path: "events.jsonl"), encoding: .utf8).split(separator: "\n").map { try JSONDecoder().decode(GatewayEvent.self, from: Data($0.utf8)) }
}

private func event(_ json: String) throws -> GatewayEvent {
    try JSONDecoder().decode(GatewayEvent.self, from: Data(json.utf8))
}

@MainActor private func chatThatHandedOff() throws -> ChatSession {
    let chat = ChatSession(fixture: vera, transcript: Transcript(), todos: [], runtime: RuntimeSessionID(rawValue: "rt-1"))
    chat.send("Delegate this to a background subagent", mode: .send)
    for event in try events().prefix(while: { $0.type != "subagent.complete" }) { chat.apply(event) }
    return chat
}

@MainActor private func listedStore() throws -> BotStore {
    let store = BotStore(fixture: [vera], statuses: [:])
    store.apply(live: [])
    return store
}

@MainActor @Test func theBotListShowsWorkingWhileTheRecordedRosterListsItsChatAndNotAfter() throws {
    let store = try listedStore()
    #expect((store.statuses[vera.id] ?? .idle) == .idle)

    let during = try recorded("roster.during.json", as: SubagentRoster.self)
    #expect(vera.isDelegating(in: during))
    store.apply(delegating: [vera.id])
    #expect(store.statuses[vera.id] == .working)
    #expect(store.liveStatuses[vera.id] == nil)

    #expect(!vera.isDelegating(in: try recorded("roster.after.json", as: SubagentRoster.self)))
    store.apply(delegating: [])
    #expect((store.statuses[vera.id] ?? .idle) == .idle)
}

@MainActor @Test func aLiveTurnOrWaitingStatusWinsOverARunningSubagent() throws {
    let store = try listedStore()
    store.apply(delegating: [vera.id])
    store.apply(live: [LiveSession(id: RuntimeSessionID(rawValue: "rt-1"), sessionKey: session, status: "waiting")])
    #expect(store.statuses[vera.id] == .waiting(nil))
    store.apply(live: [])
    #expect(store.statuses[vera.id] == .working)
}

@MainActor @Test func theChatShowsASubagentRowAfterTheTurnEndsAndGoesWhenTheChildCompletes() throws {
    let chat = try chatThatHandedOff()
    #expect(!chat.isRunning)
    let row = try #require(chat.visible.turns.last)
    #expect(row.id == Turn.subagentsID && row.status == .streaming)
    #expect(row.subagentGoal?.hasPrefix("Run `sleep 25`") == true)
    #expect(chat.transcript.turns.allSatisfy { $0.id != Turn.subagentsID })

    let rest = try events().drop(while: { $0.type != "subagent.complete" })
    chat.apply(try #require(rest.first))
    #expect(chat.visible.turns.last?.id != Turn.subagentsID)
    for event in rest.dropFirst() { chat.apply(event) }
    #expect(!chat.isRunning)
    #expect(chat.visible.turns.last?.id != Turn.subagentsID)
    #expect(chat.visible.turns.last?.reply.isEmpty == false)
}

@MainActor @Test func theSubagentRowYieldsToALiveTurnAndReturnsWhenItEndsWhileTheChildRuns() throws {
    let chat = try chatThatHandedOff()
    try chat.apply(event(#"{"type":"message.start","session_id":"rt-1","seq":900}"#))
    #expect(chat.isRunning)
    #expect(chat.visible.turns.last?.id != Turn.subagentsID)

    try chat.apply(event(#"{"type":"message.complete","session_id":"rt-1","seq":901,"payload":{"text":"ok","status":"complete"}}"#))
    #expect(chat.visible.turns.last?.id == Turn.subagentsID)
}

@MainActor @Test func aSendWhileASubagentRunsGoesOutAtOnceAndIsNeverQueued() throws {
    let chat = try chatThatHandedOff()
    chat.send("Reply with just: ok", mode: .send)
    #expect(chat.transcript.waiting.isEmpty)
    #expect(chat.transcript.turns.last?.prompt?.text == "Reply with just: ok")
    #expect(chat.transcript.turns.last?.status == .streaming)
}

@MainActor @Test func aRosterThatLightsOnlyTheBotListNeverMakesTheChatBusyElsewhere() throws {
    let chat = try chatThatHandedOff()
    let store = try listedStore()
    store.apply(delegating: [vera.id])
    ChatSessions(fixture: [vera.id: chat]).sync(with: [vera], statuses: store.liveStatuses)
    #expect(chat.visible.turns.last?.id == Turn.subagentsID)
    #expect(chat.busySince == nil)
}

@Test func theRecordedSubagentListDecodesTopLevelChildrenWithTheirGoal() throws {
    let list = try recorded("subagent.list.during.json", as: SubagentList.self)
    let child = try #require(list.subagents.first)
    #expect(child.isTopLevel)
    #expect(child.id == "sa-0-55a89b46")
    #expect(child.goal.hasPrefix("Run `sleep 25`"))
    #expect(Subagent(id: "x", goal: "", depth: 1, startedAt: .now).isTopLevel == false)
}

@Test func theRecordedResultRowReadsAsBackgroundWorkFinishedNotAUserBubble() throws {
    let transcript = Transcript(history: try recorded("bot.history.json", as: [HistoryRow].self, keys: .convertFromSnakeCase))
    let notices = transcript.visible.turns.compactMap(\.notice)
    #expect(notices == ["Background work finished"])
    #expect(transcript.visible.turns.allSatisfy { $0.prompt?.text.contains("ASYNC DELEGATION") != true })
    #expect(transcript.visible.turns.last?.reply.isEmpty == false)
}
