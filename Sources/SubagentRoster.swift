import Foundation

nonisolated struct SubagentRoster: Decodable, Sendable {
    struct Entry: Decodable, Sendable {
        let sessionID: String
        let subagents: Int

        private enum CodingKeys: String, CodingKey {
            case subagents
            case sessionID = "session_id"
        }
    }

    let sessions: [Entry]
}

nonisolated extension Bot {
    func isDelegating(in roster: SubagentRoster) -> Bool {
        guard let session = canonicalSession else { return false }
        return roster.sessions.contains { $0.subagents > 0 && [session.id.rawValue, session.resolvedID.rawValue].contains($0.sessionID) }
    }
}
