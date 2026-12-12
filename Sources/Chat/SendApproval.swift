import Foundation

nonisolated struct SendApproval: Equatable, Sendable {
    struct Field: Equatable, Sendable {
        let label: String
        let values: [String]
    }

    static let titles: [String: LocalizedStringResource] = [
        "send_message": "Send email", "send_email": "Send email", "send_draft": "Send draft",
        "reply": "Reply", "reply_all": "Reply all", "reply_to_message": "Reply",
        "forward": "Forward", "forward_message": "Forward",
        "create_draft": "Save draft", "update_draft": "Update draft",
    ]

    private static let bodyKeys = ["body", "forwardText", "text", "message", "content"]
    private static let hiddenKeys: Set<String> = ["to", "cc", "bcc", "subject", "htmlBody", "attachments", "includeSignature", "draftId", "replyThreadId", "replyToMessageId", "messageId", "replyAll"]

    let tool: String
    let server: String
    let recipients: [Field]
    let subject: String?
    let body: String?
    let isHTML: Bool
    let attachments: [String]
    let others: [Field]
    let isReplyAll: Bool
    let isSavedDraft: Bool
    let isCutShort: Bool
    let rawArguments: String?

    var title: LocalizedStringResource {
        if isSavedDraft { return "Send saved draft" }
        if isReplyAll { return "Reply all" }
        return Self.titles[tool] ?? "\(tool)"
    }

    static func gate(of command: String) -> (tool: String, server: String)? {
        let header = /^MCP tool '([^']+)' on UNTRUSTED server '([^']+)' wants to run\./
        guard let match = command.firstMatch(of: header) else { return nil }
        return (String(match.1), String(match.2))
    }

    static func target(of command: String) -> (tool: String, server: String)? {
        gate(of: command).flatMap { titles[$0.tool] == nil ? nil : $0 }
    }

    static func arguments(in command: String) -> (fields: [String: JSONValue]?, raw: String?) {
        guard let range = command.range(of: "Arguments:") else { return (nil, nil) }
        let raw = command[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return (try? JSONDecoder().decode([String: JSONValue].self, from: Data(raw.utf8)), raw)
    }

    init?(command: String, servers: Set<String>) {
        guard let target = Self.target(of: command), servers.contains(target.server) else { return nil }

        self.tool = target.tool
        self.server = target.server

        let (arguments, raw) = Self.arguments(in: command)
        let fields = arguments ?? [:]
        self.isCutShort = arguments == nil
        self.rawArguments = arguments == nil ? raw.map(Self.clean) : nil

        let to = Self.addresses(fields["to"])
        let cc = Self.addresses(fields["cc"])
        let bcc = Self.addresses(fields["bcc"])
        self.recipients = arguments == nil ? [] : [Field(label: "To", values: to), Field(label: "Cc", values: cc), Field(label: "Bcc", values: bcc)]
            .filter { !$0.values.isEmpty }
        self.subject = fields["subject"].map { Self.oneLine(Self.strings($0).joined(separator: " ")) }

        let bodyKey = Self.bodyKeys.first { fields[$0] != nil }
        let plain = bodyKey.flatMap { fields[$0] }.map { Self.strings($0).joined(separator: "\n") }
        let html = fields["htmlBody"].map { Self.plainText(fromHTML: Self.strings($0).joined(separator: "\n")) }
        self.body = plain ?? html
        self.isHTML = plain == nil && html != nil

        if case .array(let items) = fields["attachments"] {
            self.attachments = items.map { item in
                guard case .object(let file) = item, case .string(let name) = file["filename"] else { return "Attachment" }
                return Self.oneLine(name)
            }
        } else {
            self.attachments = []
        }

        self.isReplyAll = fields["replyAll"] == .bool(true)
        self.isSavedDraft = target.tool == "send_message" && fields["draftId"] != nil && fields["subject"] == nil && fields["htmlBody"] == nil && bodyKey == nil && to.isEmpty && cc.isEmpty
        self.others = fields.sorted { $0.key < $1.key }
            .filter { !Self.hiddenKeys.contains($0.key) && $0.key != bodyKey }
            .map { Field(label: Self.oneLine($0.key), values: [Self.oneLine(Self.strings($0.value).joined(separator: ", "))]) }
    }

    private static func addresses(_ value: JSONValue?) -> [String] {
        (value.map(strings) ?? [])
            .flatMap { $0.split(whereSeparator: { ",;".contains($0) }) }
            .map { oneLine(String($0)) }
            .filter { !$0.isEmpty }
    }

    static func strings(_ value: JSONValue) -> [String] {
        if case .string(let text) = value { return [text] }
        if case .array(let items) = value { return items.flatMap(strings) }
        return [(try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? ""]
    }

    static func clean(_ text: String) -> String {
        let kept = text.unicodeScalars.filter { $0 == "\n" || $0 == "\t" || ![.control, .format].contains($0.properties.generalCategory) }
        return String(String.UnicodeScalarView(kept))
    }

    private static func oneLine(_ text: String) -> String {
        clean(text).replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
    }

    private static func plainText(fromHTML html: String) -> String {
        html.replacing(/<(script|style)[^>]*>[\s\S]*?<\/\1>/.ignoresCase(), with: "")
            .replacing(/<br\s*\/?>|<\/(p|div|li|h[1-6])>/.ignoresCase(), with: "\n")
            .replacing(/<[^>]+>/, with: "")
            .replacing("&nbsp;", with: " ")
            .replacing("&lt;", with: "<")
            .replacing("&gt;", with: ">")
            .replacing("&quot;", with: "\"")
            .replacing("&#39;", with: "'")
            .replacing("&amp;", with: "&")
            .replacing(/\n{3,}/, with: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
