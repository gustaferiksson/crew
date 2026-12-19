import Foundation
import Synchronization

nonisolated struct RuntimeSessionID: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String
}

nonisolated struct StoredSessionID: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String
}

nonisolated enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

nonisolated enum GatewayStatus: Equatable, Sendable {
    case idle
    case connecting
    case connected
    case retrying(after: Duration)
    case stopped(HermesError)
}

nonisolated enum GatewayError: Error, Equatable {
    case notConnected
    case disconnected
    case timedOut
    case silent
    case ticketRejected
    case unexpectedFrame
    case rpc(code: Int, message: String)
}

nonisolated struct GatewayEvent: Decodable, Sendable {
    let type: String
    let sessionID: RuntimeSessionID?
    let seq: Int?
    let payload: JSONValue?

    private enum CodingKeys: String, CodingKey {
        case type, seq, payload
        case sessionID = "session_id"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        sessionID = try container.decodeIfPresent(String.self, forKey: .sessionID).flatMap { $0.isEmpty ? nil : RuntimeSessionID(rawValue: $0) }
        seq = try container.decodeIfPresent(Int.self, forKey: .seq)
        payload = try container.decodeIfPresent(JSONValue.self, forKey: .payload)
    }
}

nonisolated struct ServerRequest: Decodable, Sendable, Identifiable {
    let id: String
    let method: String
    let sessionID: RuntimeSessionID?
    let params: JSONValue
    var endsAt: Date?

    private enum CodingKeys: String, CodingKey {
        case id, method, params
    }

    private enum ParamKeys: String, CodingKey {
        case sessionID = "session_id"
    }

    init(id: String, method: String, sessionID: RuntimeSessionID?, params: JSONValue, endsAt: Date? = nil) {
        self.id = id
        self.method = method
        self.sessionID = sessionID
        self.params = params
        self.endsAt = endsAt
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        method = try container.decode(String.self, forKey: .method)
        params = try container.decodeIfPresent(JSONValue.self, forKey: .params) ?? .object([:])
        sessionID = try? container.nestedContainer(keyedBy: ParamKeys.self, forKey: .params).decodeIfPresent(RuntimeSessionID.self, forKey: .sessionID)
    }
}

nonisolated extension ServerRequest {
    /// Hermes 1.0.0 announces approvals and single questions as `approval.request`/`clarify.request` events and in `session.resume`'s `prompts`, answered by `approval.respond`/`clarify.respond` on the prompt id.
    init?(prompt: JSONValue?, in session: RuntimeSessionID) {
        guard case .object(var fields) = prompt, case .string(let id) = fields["prompt_id"], case .string(let kind) = fields["kind"], kind == "approval" || kind == "clarify" else { return nil }
        fields["session_id"] = .string(session.rawValue)
        fields["request_id"] = .string(id)
        if kind == "clarify" {
            fields["questions"] = .array([.object(["qid": .string(id), "question": fields["question"] ?? .string(""), "choices": fields["choices"] ?? .null, "multi_select": fields["multi_select"] ?? .null])])
        }
        let endsAt: Date? = if case .number(let seconds) = fields["remaining_s"] { Date.now.addingTimeInterval(seconds) } else { nil }
        self.init(id: id, method: kind, sessionID: session, params: .object(fields), endsAt: endsAt)
    }

    /// A request seen the moment it opens: `timeout_s` counts from now. A `session.resume` entry has no elapsed time, so only its `remaining_s` gives an end.
    init?(liveEvent prompt: JSONValue?, in session: RuntimeSessionID) {
        self.init(prompt: prompt, in: session)
        guard endsAt == nil, case .object(let fields) = prompt, case .number(let seconds) = fields["timeout_s"] else { return }
        endsAt = Date.now.addingTimeInterval(seconds)
    }
}

nonisolated struct EventReplay: Decodable, Sendable {
    let events: [GatewayEvent]
    let latestSeq: Int
    let truncated: Bool
    let epoch: String
    let openRequests: [ServerRequest]

    private enum CodingKeys: String, CodingKey {
        case events, truncated, epoch
        case latestSeq = "latest_seq"
        case openRequests = "open_requests"
    }
}

nonisolated final class Broadcast<Element: Sendable>: Sendable {
    private let continuations = Mutex<[UUID: AsyncStream<Element>.Continuation]>([:])

    func stream() -> AsyncStream<Element> {
        let (stream, continuation) = AsyncStream.makeStream(of: Element.self)
        let id = UUID()
        continuation.onTermination = { [weak self] _ in
            self?.continuations.withLock { $0[id] = nil }
        }
        continuations.withLock { $0[id] = continuation }
        return stream
    }

    func yield(_ element: Element) {
        for continuation in continuations.withLock({ Array($0.values) }) {
            continuation.yield(element)
        }
    }
}

nonisolated extension GatewayError {
    var endsPrompt: Bool {
        guard case .rpc(_, let message) = self else { return false }
        return message.hasPrefix("stale_")
    }
}

nonisolated extension GatewayError: LocalizedError {
    var errorDescription: String? {
        guard case .rpc(_, let message) = self else { return nil }
        return message
    }
}
