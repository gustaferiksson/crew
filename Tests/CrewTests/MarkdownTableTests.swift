import Foundation
import Testing

nonisolated private let fixture = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/chat.markdown-table.history.json")

private func tableReply() throws -> String {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let page = try JSONSerialization.jsonObject(with: Data(contentsOf: fixture)) as? [String: Any]
    let rows = try decoder.decode([HistoryRow].self, from: JSONSerialization.data(withJSONObject: page?["messages"] ?? []))
    return try #require(Transcript(history: rows).turns.first?.reply)
}

@Suite struct MarkdownTableTests {
    @Test func aRecordedTableIsOneBlockBetweenItsParagraphs() throws {
        let blocks = markdownBlocks(from: try tableReply())

        #expect(blocks.count == 3, "got \(blocks.map(\.kind))")
        guard case .table(let table) = blocks[1].kind else {
            Issue.record("expected a table, got \(blocks[1].kind)")
            return
        }
        #expect(table.rows.count == 4)
        #expect(table.rows.allSatisfy { $0.count == 3 })
        #expect(table.rows[0].map { String($0.characters) } == ["Option", "What you get", "What's missing"])
        let stash = table.rows[1][0]
        #expect(String(stash.characters) == "Stash")
        #expect(stash.runs.contains { $0.link == URL(string: "https://github.com/Mrlopez62/stash") })
        #expect(stash.runs.contains { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true })
    }

    @Test func aTableSplitsTheReplySegmentsLikeACard() throws {
        let segments = replySegments(from: try tableReply())

        #expect(segments.count == 3)
        guard case .text = segments[0], case .table(let table) = segments[1], case .text = segments[2] else {
            Issue.record("expected text, table, text, got \(segments)")
            return
        }
        #expect(table.rows.count == 4)
    }

    @Test func aTableStillStreamingStaysTextUntilItsSeparatorRowArrives() {
        let header = "| Option | Price |"

        #expect(markdownBlocks(from: header).allSatisfy { $0.kind == .paragraph })
        let streaming = markdownBlocks(from: "\(header)\n|---|---|\n| Stash |")
        guard case .table(let table) = streaming.first?.kind else {
            Issue.record("expected a table once the separator arrived")
            return
        }
        #expect(table.rows.map(\.count) == [2, 1])
    }
}
