import Foundation

nonisolated struct SendApproval: Equatable, Sendable {
    struct Field: Equatable, Sendable {
        let label: String
        let value: String
    }

    static let tools: Set<String> = ["send_message", "send_email", "send_draft", "reply", "reply_all", "reply_to_message", "forward", "forward_message", "create_draft"]

    let tool: String
    let server: String
    let recipients: [Field]
    let subject: String?
    let body: String?
    let others: [Field]
    let isCutShort: Bool
    let rawArguments: String?

    init?(command: String, servers: Set<String>) {
        let header = /^MCP tool '([^']+)' on UNTRUSTED server '([^']+)' wants to run\./
        guard let match = command.firstMatch(of: header), Self.tools.contains(String(match.1)), servers.contains(String(match.2)) else { return nil }

        self.tool = String(match.1)
        self.server = String(match.2)

        let raw = command.range(of: "Arguments:").map { command[$0.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines) }
        let arguments = raw.flatMap { try? JSONDecoder().decode([String: JSONValue].self, from: Data($0.utf8)) }
        self.isCutShort = arguments == nil
        self.rawArguments = arguments == nil ? raw : nil

        let labels = ["to": "To", "cc": "Cc", "bcc": "Bcc"]
        let bodyKeys = ["body", "text", "message", "content", "html"]
        let fields = (arguments ?? [:]).sorted { $0.key < $1.key }
        let bodyKey = bodyKeys.first { key in fields.contains { $0.key == key } }
        self.recipients = ["to", "cc", "bcc"].compactMap { key in
            fields.first { $0.key == key }.map { Field(label: labels[key] ?? key, value: Self.text($0.value)) }
        }
        self.subject = fields.first { $0.key == "subject" }.map { Self.text($0.value) }
        self.body = bodyKey.flatMap { key in fields.first { $0.key == key } }.map { Self.text($0.value) }
        self.others = fields
            .filter { labels[$0.key] == nil && $0.key != "subject" && $0.key != bodyKey }
            .map { Field(label: $0.key, value: Self.text($0.value)) }
    }

    private static func text(_ value: JSONValue) -> String {
        if case .string(let text) = value { return text }
        if case .array(let items) = value { return items.map(text).joined(separator: ", ") }
        return (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
