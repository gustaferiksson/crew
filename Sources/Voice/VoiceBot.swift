import Foundation

nonisolated struct VoiceBot: Codable, Hashable, Identifiable, Sendable {
    let name: String
    let title: String
    let session: String?
    let lastActive: Date?
    let shape: String
    let color: String
    let expression: String?
    let hidden: Bool
    var server: String? = nil
    var serverName: String? = nil

    static let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.dev.gustaf.crew")
    static let cacheURL = container?.appending(path: "Library/Caches/voice-bots.json")

    static func photoDirectory(of server: String?) -> URL? {
        container?.appending(path: server.map { "Library/Caches/servers/\($0)/avatars" } ?? "Library/Caches/avatars")
    }

    var id: String { server.map { "\(name)@\($0)" } ?? name }

    var label: String { serverName.map { "\(title) · \($0)" } ?? title }

    var chatURL: URL {
        URL(string: "crew://chat")!.appending(path: id)
    }

    static func cached(at url: URL? = cacheURL) -> [VoiceBot] {
        let bots = saved(at: url)
        return bots.map { bot in
            guard !bots.contains(where: { $0.title == bot.title && $0.server != bot.server && !$0.hidden }) else { return bot }
            var unique = bot
            unique.serverName = nil
            return unique
        }
    }

    @MainActor static func save(_ bots: [VoiceBot], of server: String?, to url: URL) -> Bool {
        let others = saved(at: url).filter { $0.server != server }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = try? encoder.encode((others + bots).sorted { ($0.server ?? "") < ($1.server ?? "") })
        guard let data, data != (try? Data(contentsOf: url)) else { return false }

        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        return true
    }

    private static func saved(at url: URL?) -> [VoiceBot] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return url.flatMap { try? Data(contentsOf: $0) }.flatMap { try? decoder.decode([VoiceBot].self, from: $0) } ?? []
    }

    static func onServer(of id: String?, in bots: [VoiceBot]) -> [VoiceBot] {
        guard let id else { return bots }
        let server = id.split(separator: "@", maxSplits: 1).dropFirst().first.map(String.init)
        return bots.filter { $0.server == server }
    }

    static func choose(_ id: String?, from bots: [VoiceBot]) -> VoiceBot? {
        let candidates = onServer(of: id, in: bots)
        return candidates.first { $0.id == id } ?? candidates.filter { !$0.hidden }.max { ($0.lastActive ?? .distantPast) < ($1.lastActive ?? .distantPast) }
    }
}
