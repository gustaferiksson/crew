import Foundation
import Testing

nonisolated private let fixture = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/chat.reactions.contract.v0.23.6.json")

private func recorded() throws -> Transcript {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let page = try JSONSerialization.jsonObject(with: Data(contentsOf: fixture)) as? [String: Any]
    let rows = try decoder.decode([HistoryRow].self, from: JSONSerialization.data(withJSONObject: page?["messages"] ?? []))
    return Transcript(history: rows)
}

@Suite struct ReactionScenarioTests {
    @Test func historyRowsCarryEachSidesReactionsAndRowIDs() throws {
        let turns = try recorded().turns

        #expect(turns.map(\.promptRow) == [211, 327])
        #expect(turns.map(\.replyRow) == [212, 328])
        #expect(turns[0].promptReactions == [Reaction(emoji: "\u{2764}\u{FE0F}", author: "user")])
        #expect(turns[0].replyReactions == [Reaction(emoji: "\u{1F44D}", author: "user"), Reaction(emoji: "\u{1F602}", author: "agent")])
        #expect(turns[1].promptReactions == nil)
        #expect(turns[1].replyReactions == [Reaction(emoji: "\u{2753}", author: "agent")])
    }

    @Test func aReactionEventUpdatesTheTurnThatOwnsTheRow() throws {
        var transcript = try recorded()

        transcript.setReactions([], row: 212)
        transcript.setReactions([Reaction(emoji: "\u{1F44E}", author: "agent")], row: 327)

        #expect(transcript.turns[0].replyReactions == [])
        #expect(transcript.turns[1].promptReactions == [Reaction(emoji: "\u{1F44E}", author: "agent")])
        #expect(transcript.turns[0].promptReactions?.count == 1)
    }

    @Test func reactingToAFreshTurnAdoptsTheRowTheServerNames() throws {
        var transcript = Transcript(turns: [Turn(id: "live", reply: "Done.", status: .complete, startedAt: .now)])

        transcript.setReactions([Reaction(emoji: "\u{1F44D}", author: "user")], on: .reply, row: 901, in: "live")

        #expect(transcript.turns[0].replyRow == 901)
        #expect(transcript.turns[0].replyReactions?.first?.emoji == "\u{1F44D}")
    }
}
