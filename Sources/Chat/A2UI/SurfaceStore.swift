import A2UICore
import Combine
import CryptoKit
import Foundation
import Observation
import OrderedJSON
import SwiftUI

private let blockLimit = 64 * 1024
private let contextValueLimit = 8 * 1024

extension EnvironmentValues {
    @Entry var surfaces: SurfaceStore?
}

@Observable
final class SurfaceStore {
    enum Block: Equatable {
        case surfaces(created: [String], revised: [String], updated: [String])
        case lost
        case failed(String)
    }

    private struct Parsed {
        let messages: [String: [OrderedJSON.JSONValue]]
        let created: [String]
        let updated: [String]
        let hash: String
    }

    private(set) var blocks: [String: Block] = [:]
    private(set) var owners: [String: String] = [:]
    private(set) var choices: [String: String] = [:]
    private(set) var isBusy = false
    private(set) var newest: ChatPins.Card?
    private(set) var present: Set<String> = []
    private(set) var cardTurns: [String: Turn.ID] = [:]
    @ObservationIgnored var send: (String) -> Void = { _ in }
    @ObservationIgnored var saved: (state: CardState, chat: String)?
    @ObservationIgnored private(set) lazy var processor = {
        let processor = MessageProcessor(catalogs: crewCatalogs)
        processor.outboundListener = { [weak self] message in
            MainActor.assumeIsolated { self?.forward(message) }
        }
        return processor
    }()
    @ObservationIgnored private(set) var sources: [String: [String]] = [:]
    @ObservationIgnored private var parsed: [String: Parsed] = [:]
    @ObservationIgnored private var replyBlocks: [String: [String]] = [:]
    @ObservationIgnored private var previews: [String: (healed: String, processor: MessageProcessor)] = [:]
    @ObservationIgnored private var fingerprints: [String: String] = [:]
    @ObservationIgnored private var updateHashes: [String: [String]] = [:]
    @ObservationIgnored private var lastData: [String: OrderedJSON.JSONValue] = [:]
    @ObservationIgnored private var watches: [String: AnyCancellable] = [:]
    @ObservationIgnored private var isApplying = false

    func sync(_ transcript: Transcript, pinned: [ChatPins.PinnedCard] = []) {
        let replies = transcript.turns.filter { $0.status != .streaming && $0.reply.contains("a2ui") }.map { (turn: $0, blocks: read($0.reply)) }
        var known = Set<String>()
        let loaded = replies.flatMap(\.blocks).filter { known.insert($0).inserted }
        while !replay(loaded, pinned: pinned) {}

        var choices: [String: String] = [:]
        var cards: [ChatPins.Card] = []
        var cardTurns: [String: Turn.ID] = [:]
        for turn in transcript.turns {
            if let action = turn.hiddenText.flatMap(SentAction.init(text:)) {
                choices[action.surfaceId] = action.sourceComponentId
            }
        }
        for (turn, sources) in replies {
            for source in sources {
                guard case .surfaces(let ids, _, _) = blocks[source] else { continue }
                cards += ids.filter { processor.surfaceGroupModel[$0]?.isInline != true }
                    .map { ChatPins.Card(surface: $0, source: source, finishedAt: turn.finishedAt ?? turn.startedAt) }
                for id in ids where owners[id] == source {
                    cardTurns[id] = turn.id
                }
            }
        }
        if choices != self.choices { self.choices = choices }
        if cardTurns != self.cardTurns { self.cardTurns = cardTurns }
        if cards.last != newest { newest = cards.last }
        let present = Set(cards.map(\.surface)).union(pinned.filter { $0.isKept && processor.surfaceGroupModel[$0.surface]?.isInline == false }.map(\.surface))
        if present != self.present { self.present = present }
        let isBusy = transcript.turns.last?.status == .streaming
        if isBusy != self.isBusy { self.isBusy = isBusy }
        if !isBusy { previews.removeAll() }
        restore()
    }

    func preview(_ partial: String) -> SurfaceViewModel? {
        guard partial.utf8.count <= blockLimit, let healed = healedA2UIPrefix(partial),
              let id = healed.firstMatch(of: /"createSurface"\s*:\s*\{\s*"surfaceId"\s*:\s*"([^"]+)"/).map({ String($0.1) })
        else { return nil }
        if let previewed = previews[id], previewed.healed == healed { return previewed.processor.surfaceGroupModel[id] }
        guard let payload = try? JSONDecoder().decode(OrderedJSON.JSONValue.self, from: Data(healed.utf8)) else { return nil }
        let processor = MessageProcessor(catalogs: crewCatalogs)
        guard (try? processor.processMessages(payload)) != nil, let model = processor.surfaceGroupModel[id] else { return nil }
        previews[id] = (healed, processor)
        return model
    }

    private func read(_ reply: String) -> [String] {
        if let known = replyBlocks[reply] { return known }
        let sources = markdownBlocks(from: a2uiFenced(reply))
            .filter { $0.kind == .code(language: "a2ui") }
            .map { String($0.content.characters).trimmingCharacters(in: .newlines) }
        replyBlocks[reply] = sources
        return sources
    }

    private func parse(_ source: String) -> Parsed? {
        if case .failed = blocks[source] { return nil }
        if let known = parsed[source] { return known }
        guard source.utf8.count <= blockLimit else {
            blocks[source] = .failed(String(localized: "It's larger than 64 KB."))
            return nil
        }
        guard let payload = try? JSONDecoder().decode(OrderedJSON.JSONValue.self, from: Data(source.utf8)) else {
            blocks[source] = .failed(String(localized: "It isn't valid JSON."))
            return nil
        }

        let all = (payload.arrayValue ?? [payload]).map { message in
            (surface: ["createSurface", "updateComponents", "updateDataModel", "deleteSurface"].compactMap { message[$0]?["surfaceId"]?.stringValue }.first, message: message)
        }
        let messages = all.compactMap { entry in entry.surface.map { (surface: $0, message: entry.message) } }
        if messages.count < all.count || all.isEmpty {
            do {
                try processor.processMessages(.array(all.filter { $0.surface == nil }.map(\.message)))
            } catch {
                blocks[source] = .failed(String(describing: error))
                return nil
            }
        }

        let created = messages.filter { $0.message["createSurface"] != nil }.map(\.surface)
        let updated = messages.filter { ($0.message["updateComponents"] ?? $0.message["updateDataModel"]) != nil && !created.contains($0.surface) }.map(\.surface)
        let block = Parsed(
            messages: Dictionary(grouping: messages, by: \.surface).mapValues { $0.map(\.message) },
            created: created,
            updated: updated.reduce(into: []) { if !$0.contains($1) { $0.append($1) } },
            hash: SHA256.hash(data: Data(source.utf8)).map { String(format: "%02x", $0) }.joined()
        )
        parsed[source] = block
        return block
    }

    private func replay(_ loaded: [String], pinned: [ChatPins.PinnedCard]) -> Bool {
        var timelines: [String: [String]] = [:]
        for card in pinned {
            let older = (card.blocks ?? []).filter { !loaded.contains($0) && parse($0) != nil }
            if let first = older.first, first == card.blocks?.first { timelines[card.surface] = older }
        }
        for source in loaded {
            guard let block = parse(source) else { continue }
            let isLost = block.created.isEmpty && !block.updated.isEmpty && block.updated.allSatisfy { timelines[$0] == nil }
            let shown = isLost ? Block.lost : .surfaces(created: block.created, revised: block.created.filter { timelines[$0] != nil }, updated: block.updated)
            if blocks[source] != shown { blocks[source] = shown }
            for id in block.messages.keys {
                if block.created.contains(id) {
                    timelines[id] = [source]
                } else {
                    timelines[id]?.append(source)
                }
            }
        }
        return timelines.allSatisfy { id, timeline in sources[id] == timeline || apply(timeline, to: id) }
    }

    private func apply(_ timeline: [String], to id: String) -> Bool {
        let applied = sources[id] ?? []
        let isContinuation = !applied.isEmpty && timeline.starts(with: applied)
        let lastSeen = applied.last.flatMap(timeline.lastIndex) ?? -1
        isApplying = true
        defer { isApplying = false }

        if !isContinuation {
            if processor.surfaceGroupModel[id] != nil {
                try? processor.processMessages(["version": "v0.9", "deleteSurface": ["surfaceId": .string(id)]])
            }
            sources[id] = []
            updateHashes[id] = []
        }
        for (index, source) in timeline.enumerated().dropFirst(isContinuation ? applied.count : 0) {
            guard let block = parse(source), let messages = block.messages[id] else { continue }
            do {
                try processor.processMessages(.array(messages))
            } catch {
                blocks[source] = .failed(String(describing: error))
                sources[id] = nil
                return false
            }
            sources[id]?.append(source)
            if index == 0 {
                owners[id] = source
                fingerprints[id] = id + ":" + block.hash
                watch(id)
                continue
            }
            let paths = messages.compactMap { $0["updateDataModel"] }.map { $0["path"]?.stringValue ?? "/" }
            guard !paths.isEmpty else { continue }
            updateHashes[id, default: []].append(block.hash)
            guard let saved, let fingerprint = fingerprints[id] else { continue }
            saved.state.botUpdated(index < lastSeen ? [] : paths, with: block.hash, on: fingerprint, in: saved.chat)
        }
        return true
    }

    private func watch(_ id: String) {
        guard let data = processor.surfaceGroupModel[id]?.dataModel else { return }
        lastData[id] = data.data
        watches[id] = data.dataPublisher.sink { [weak self] new in
            self?.dataChanged(id, to: new)
        }
    }

    private func dataChanged(_ id: String, to new: OrderedJSON.JSONValue) {
        let old = lastData[id]
        lastData[id] = new
        guard !isApplying, let saved, let fingerprint = fingerprints[id] else { return }

        let changes = changedLeaves(from: old, to: new, at: "")
        guard !changes.isEmpty else { return }
        saved.state.userChanged(changes, on: fingerprint, after: updateHashes[id] ?? [], in: saved.chat)
    }

    private func restore() {
        guard let saved else { return }
        isApplying = true
        defer { isApplying = false }

        for (id, fingerprint) in fingerprints {
            guard let data = processor.surfaceGroupModel[id]?.dataModel else { continue }
            for (path, value) in saved.state.values(of: fingerprint, in: saved.chat) where data.get(path) != value {
                data.set(path, value: value)
            }
        }
    }

    private func forward(_ message: RendererToAgentMessage) {
        guard case .action(let action) = message else { return }
        let context = action.context.mapValues { value in
            ((try? sentActionEncoder.encode(value).count) ?? .max) <= contextValueLimit ? value : .string("(not sent: over 8 KB)")
        }
        let sent = SentAction(name: action.name, surfaceId: action.surfaceID, sourceComponentId: action.sourceComponentID, context: context)
        guard let json = try? sentActionEncoder.encode(sent) else { return }
        send("<a2ui-action>\(String(decoding: json, as: UTF8.self))</a2ui-action>")
    }
}

nonisolated private func changedLeaves(from old: OrderedJSON.JSONValue?, to new: OrderedJSON.JSONValue?, at path: String) -> [String: OrderedJSON.JSONValue] {
    if old == new { return [:] }
    if case .object(let before)? = old, case .object(let after)? = new {
        return Set(before.keys).union(after.keys).reduce(into: [:]) { changes, key in
            let escaped = key.replacing("~", with: "~0").replacing("/", with: "~1")
            changes.merge(changedLeaves(from: before[key], to: after[key], at: path + "/" + escaped)) { $1 }
        }
    }
    if case .array(let before)? = old, case .array(let after)? = new, before.count == after.count {
        return before.indices.reduce(into: [:]) { changes, index in
            changes.merge(changedLeaves(from: before[index], to: after[index], at: "\(path)/\(index)")) { $1 }
        }
    }
    return [path: new ?? .null]
}

nonisolated private let sentActionEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return encoder
}()

nonisolated private struct SentAction: Codable {
    let name: String
    let surfaceId: String
    let sourceComponentId: String
    let context: [String: OrderedJSON.JSONValue]

    init(name: String, surfaceId: String, sourceComponentId: String, context: [String: OrderedJSON.JSONValue]) {
        self.name = name
        self.surfaceId = surfaceId
        self.sourceComponentId = sourceComponentId
        self.context = context
    }

    init?(text: String) {
        guard let json = text.firstMatch(of: /<a2ui-action>([\s\S]*)<\/a2ui-action>/)?.1,
              let action = try? JSONDecoder().decode(Self.self, from: Data(json.utf8))
        else { return nil }
        self = action
    }
}
