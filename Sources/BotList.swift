import Foundation

struct BotList {
    let bots: [Bot]
    let statuses: [Bot.ID: BotStatus]

    var favourites: [Bot] {
        ranked.filter { $0.meta.pinned == true && $0.meta.hidden != true }
            .sorted { ($0.server ?? "", $0.meta.pinOrder ?? .max) < ($1.server ?? "", $1.meta.pinOrder ?? .max) }
    }

    var hidden: [Bot] {
        ranked.filter { $0.meta.hidden == true }
    }

    var hasUnreadHidden: Bool {
        hidden.contains { statuses[$0.id] == .unread }
    }

    var sections: [BotSection] {
        let listed = ranked.filter { $0.meta.pinned != true && $0.meta.hidden != true }
        let isFiled = { (bot: Bot) in bot.meta.sectionID?.isEmpty == false && bot.meta.sectionName?.isEmpty == false }
        let filed = Dictionary(grouping: listed.filter(isFiled)) { $0.meta.sectionID ?? "" }
        let named = filed
            .map { BotSection(id: $0.key, name: $0.value.first?.meta.sectionName, bots: $0.value) }
            .sorted { ($0.name ?? "").localizedStandardCompare($1.name ?? "") == .orderedAscending }
        let unfiled = listed.filter { !isFiled($0) }
        guard !unfiled.isEmpty else { return named }
        return named + [BotSection(id: "", name: named.isEmpty ? nil : String(localized: "Other"), bots: unfiled)]
    }

    var sectionTags: [SectionTag] {
        Set(bots.compactMap { bot in
            guard let id = bot.meta.sectionID, let name = bot.meta.sectionName, !id.isEmpty, !name.isEmpty else { return nil }
            return SectionTag(id: id, name: name)
        })
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var ranked: [Bot] {
        let rank = { (bot: Bot) -> Int in
            let status = statuses[bot.id] ?? .idle
            if case .waiting = status { return 3 }
            if status == .working { return 2 }
            return status == .unread ? 1 : 0
        }
        return bots
            .sorted { lhs, rhs in
                guard rank(lhs) == rank(rhs) else { return rank(lhs) > rank(rhs) }
                return (lhs.canonicalSession?.lastActive ?? .distantPast) > (rhs.canonicalSession?.lastActive ?? .distantPast)
            }
    }
}
