import Foundation

nonisolated struct SendApproval: Equatable, Sendable {
    struct Field: Equatable, Sendable {
        let label: String
        let values: [String]
    }

    static let titles: [String: LocalizedStringResource] = [
        "send_message": "Send email", "send_email": "Send email", "send_draft": "Send draft",
        "reply": "Reply", "reply_all": "Reply all", "reply_to_message": "Reply",
        "forward": "Forward", "forward_message": "Forward", "create_draft": "Save draft",
    ]

    let tool: String
    let server: String
    let recipients: [Field]
    let subject: String?
    let body: String?
    let others: [Field]
    let isCutShort: Bool
    let rawArguments: String?

    var title: LocalizedStringResource {
        Self.titles[tool] ?? "\(tool)"
    }

    static func target(of command: String) -> (tool: String, server: String)? {
        let header = /^MCP tool '([^']+)' on UNTRUSTED server '([^']+)' wants to run\./
        guard let match = command.firstMatch(of: header), titles[String(match.1)] != nil else { return nil }
        return (String(match.1), String(match.2))
    }

    init?(command: String, servers: Set<String>) {
        guard let target = Self.target(of: command), servers.contains(target.server) else { return nil }

        self.tool = target.tool
        self.server = target.server

        let raw = command.range(of: "Arguments:").map { command[$0.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines) }
        let arguments = raw.flatMap { try? JSONDecoder().decode([String: JSONValue].self, from: Data($0.utf8)) }
        self.isCutShort = arguments == nil
        self.rawArguments = arguments == nil ? raw.map(Self.clean) : nil

        let fields = (arguments ?? [:]).sorted { $0.key < $1.key }
        let bodyKey = ["body", "text", "message", "content", "html"].first { key in fields.contains { $0.key == key } }
        let recipientKeys = ["to": "To", "cc": "Cc", "bcc": "Bcc"]
        self.recipients = ["to", "cc", "bcc"].compactMap { key in
            let values = fields.first { $0.key == key }.map { Self.strings($0.value) } ?? []
            let addresses = values.flatMap { $0.split(whereSeparator: { ",;".contains($0) }) }.map { Self.oneLine(String($0)) }.filter { !$0.isEmpty }
            return addresses.isEmpty ? nil : Field(label: recipientKeys[key] ?? key, values: addresses)
        }
        self.subject = fields.first { $0.key == "subject" }.map { Self.oneLine(Self.strings($0.value).joined(separator: " ")) }
        self.body = bodyKey.flatMap { key in fields.first { $0.key == key } }.map { Self.strings($0.value).joined(separator: "\n") }
        self.others = fields
            .filter { recipientKeys[$0.key] == nil && $0.key != "subject" && $0.key != bodyKey }
            .map { Field(label: Self.oneLine($0.key), values: [Self.oneLine(Self.strings($0.value).joined(separator: ", "))]) }
    }

    private static func strings(_ value: JSONValue) -> [String] {
        if case .string(let text) = value { return [clean(text)] }
        if case .array(let items) = value { return items.flatMap(strings) }
        return [(try? JSONEncoder().encode(value)).map { clean(String(decoding: $0, as: UTF8.self)) } ?? ""]
    }

    private static func clean(_ text: String) -> String {
        let kept = text.unicodeScalars.filter { $0 == "\n" || $0 == "\t" || ![.control, .format].contains($0.properties.generalCategory) }
        return String(String.UnicodeScalarView(kept))
    }

    private static func oneLine(_ text: String) -> String {
        text.replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
    }
}
