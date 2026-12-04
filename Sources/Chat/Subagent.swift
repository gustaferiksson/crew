import Foundation

nonisolated struct Subagent: Equatable, Identifiable, Sendable {
    let id: String
    let goal: String
    let depth: Int?
    let startedAt: Date

    var isTopLevel: Bool { (depth ?? 0) == 0 }
}

nonisolated extension Subagent: Decodable {
    private enum CodingKeys: String, CodingKey {
        case goal, depth
        case id = "subagent_id"
        case startedAt = "started_at"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        goal = (try? container.decodeIfPresent(String.self, forKey: .goal)) ?? ""
        depth = try? container.decodeIfPresent(Int.self, forKey: .depth)
        startedAt = (try? container.decodeIfPresent(Double.self, forKey: .startedAt)).map(Date.init(timeIntervalSince1970:)) ?? .now
    }
}

nonisolated struct SubagentList: Decodable, Sendable {
    let subagents: [Subagent]
}

nonisolated extension Turn {
    static let subagentsID = "subagents"

    var subagentGoal: String? {
        guard id == Turn.subagentsID, case .note(let goal)? = work.first?.kind else { return nil }
        return work.count > 1 ? String(localized: "\(work.count) tasks") : goal
    }
}
