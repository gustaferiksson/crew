import CryptoKit
import Foundation
import Observation
#if os(iOS)
import WidgetKit
#endif

@Observable
final class ChatPins {
    static let shared = ChatPins()

    struct Card: Equatable {
        let surface: String
        let source: String
        let finishedAt: Date
    }

    struct Seen: Codable, Equatable {
        let fingerprint: String
        let finishedAt: Date
    }

    struct PinnedCard: Codable, Equatable {
        let surface: String
        let pinnedAt: Date
        var blocks: [String]?

        var isKept: Bool { blocks != nil }
    }

    struct Pin: Codable, Equatable {
        var seen: Seen?
        var cards: [PinnedCard] = []
        var glance: PinnedGlance?
    }

    private struct Stored: Codable {
        let since: Date
        let chats: [String: Pin]
    }

    private(set) var chats: [String: Pin]
    private var since: Date
    private let fileURL: URL?
    private let widgetURL: URL?
    private var published: [String: PinnedGlance]

    init(fileURL: URL? = URL.applicationSupportDirectory.appending(path: "pins.json"), widgetURL: URL? = PinnedGlance.fileURL) {
        let stored = fileURL.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        self.fileURL = fileURL
        self.widgetURL = widgetURL
        published = PinnedGlance.saved(at: widgetURL)
        since = stored?.since ?? .now
        chats = stored?.chats ?? [:]
        if stored == nil { save() }
    }

    init(fixture chats: [String: Pin]) {
        fileURL = nil
        widgetURL = nil
        published = [:]
        since = .distantPast
        self.chats = chats
    }

    func cards(in chat: String) -> [PinnedCard] {
        chats[chat]?.cards ?? []
    }

    func arrived(_ card: Card, in chat: String) {
        let fingerprint = card.surface + ":" + SHA256.hash(data: Data(card.source.utf8)).map { String(format: "%02x", $0) }.joined()
        let seen = chats[chat]?.seen ?? Seen(fingerprint: "", finishedAt: since)
        guard card.finishedAt > seen.finishedAt, fingerprint != seen.fingerprint else { return }
        var pin = chats[chat] ?? Pin()
        pin.seen = Seen(fingerprint: fingerprint, finishedAt: card.finishedAt)
        if !pin.cards.contains(where: { $0.surface == card.surface && $0.isKept }) {
            pin.cards = [PinnedCard(surface: card.surface, pinnedAt: .now)] + pin.cards.filter(\.isKept)
        }
        chats[chat] = pin
        save()
    }

    func pin(_ surface: String, blocks: [String], in chat: String) {
        var cards = cards(in: chat)
        if let index = cards.firstIndex(where: { $0.surface == surface }) {
            cards[index].blocks = blocks
        } else {
            cards.insert(PinnedCard(surface: surface, pinnedAt: .now, blocks: blocks), at: 0)
        }
        chats[chat, default: Pin()].cards = cards
        save()
    }

    func unpin(_ surface: String, in chat: String) {
        chats[chat]?.cards.removeAll { $0.surface == surface }
        save()
    }

    func record(_ blocks: [String: [String]], in chat: String) {
        let cards = cards(in: chat).map { card in
            PinnedCard(surface: card.surface, pinnedAt: card.pinnedAt, blocks: card.isKept ? blocks[card.surface] ?? card.blocks : nil)
        }
        guard cards != self.cards(in: chat) else { return }
        chats[chat]?.cards = cards
        save()
    }

    func show(_ glance: PinnedGlance, in chat: String) {
        guard widgetURL != nil, let card = cards(in: chat).first(where: { $0.surface == glance.surface }) else { return }
        var stamped = glance
        stamped.pinnedAt = card.pinnedAt
        guard stamped != chats[chat]?.glance else { return }
        chats[chat]?.glance = stamped
        save()
    }

    func clear(_ chat: String) {
        guard chats[chat] != nil else { return }
        chats[chat] = nil
        save()
    }

    func reset() {
        chats = [:]
        since = .now
        save()
    }

    private func save() {
        guard let fileURL else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(Stored(since: since, chats: chats)).write(to: fileURL, options: .atomic)
        publish()
    }

    private func publish() {
        let glances = chats.compactMapValues { pin in pin.glance.flatMap { glance in pin.cards.contains { $0.surface == glance.surface } ? glance : nil } }
        guard let widgetURL, glances != published || !FileManager.default.fileExists(atPath: widgetURL.path()) else { return }
        try? FileManager.default.createDirectory(at: widgetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(glances).write(to: widgetURL, options: .atomic)
        published = glances
        #if os(iOS)
        WidgetCenter.shared.reloadTimelines(ofKind: PinnedGlance.widgetKind)
        #endif
    }
}

extension ChatPins.Pin {
    // Crew 0.1.122 and older stored one card as `pinned`.
    private enum OldKeys: CodingKey {
        case pinned
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        seen = try values.decodeIfPresent(ChatPins.Seen.self, forKey: .seen)
        glance = try values.decodeIfPresent(PinnedGlance.self, forKey: .glance)
        let old = try decoder.container(keyedBy: OldKeys.self).decodeIfPresent(String.self, forKey: .pinned)
        cards = try values.decodeIfPresent([ChatPins.PinnedCard].self, forKey: .cards) ?? old.map { [ChatPins.PinnedCard(surface: $0, pinnedAt: glance?.pinnedAt ?? .now)] } ?? []
    }
}
