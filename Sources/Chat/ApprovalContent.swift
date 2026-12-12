import Foundation

private nonisolated extension Sequence {
    func firstNonNil<T>(_ transform: (Element) -> T?) -> T? {
        for element in self { if let value = transform(element) { return value } }
        return nil
    }
}

nonisolated struct ApprovalContent: Equatable, Sendable {
    struct Row: Equatable, Sendable {
        let label: String
        let value: String
    }

    private static let boilerplate = ["readonlyhint", "untrusted", "'trust:", "may modify external state"]

    struct Gate: Equatable, Sendable {
        let tool: String
        let server: String
    }

    let gate: Gate?
    let code: String?
    let summary: String?
    let rows: [Row]
    let isCutShort: Bool
    let rawArguments: String?

    var action: String? {
        gate.map { Self.words($0.tool).lowercased() }
    }

    init(command: String, description: String) {
        let (fields, raw) = SendApproval.arguments(in: command)
        let head = command.range(of: "Arguments:").map { String(command[..<$0.lowerBound]) } ?? command
        let headSentences = Self.sentences(head)
        let named = headSentences.firstNonNil { sentence in
            sentence.firstMatch(of: /[Tt]ool '([^']+)'[^'\n]*'([^']+)'/).map { (sentence, Gate(tool: String($0.1), server: String($0.2))) }
        }
        let gate = SendApproval.gate(of: command).map { Gate(tool: $0.tool, server: $0.server) } ?? named?.1
        let prose = Self.prose(headSentences.filter { $0 != named?.0 })

        self.gate = gate
        self.isCutShort = raw != nil && fields == nil
        self.rawArguments = fields == nil ? raw.map(SendApproval.clean) : nil
        self.code = gate == nil && raw == nil && !prose.isEmpty ? head.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        let summary = [code == nil ? prose : "", Self.prose(description)].filter { !$0.isEmpty }.joined(separator: " ")
        self.summary = summary.isEmpty ? nil : summary
        self.rows = (fields ?? [:]).sorted { Self.rank($0.key, $0.value) == Self.rank($1.key, $1.value) ? $0.key < $1.key : Self.rank($0.key, $0.value) < Self.rank($1.key, $1.value) }.compactMap { key, value in
            let text = Self.text(value)
            let label = Self.words(key)
            return text.isEmpty ? nil : Row(label: label.prefix(1).uppercased() + label.dropFirst(), value: text)
        }
    }

    private static let leading = ["summary", "title", "subject", "name", "to", "cc", "recipient", "recipients", "start", "end", "date", "when", "due", "location"]

    private static func rank(_ key: String, _ value: JSONValue) -> Int {
        let name = words(key).lowercased()
        if let index = leading.firstIndex(of: name) { return index }
        if name == "id" || name.hasSuffix(" id") { return leading.count + 2 }
        if text(value).count > 80 || text(value).contains("\n") { return leading.count + 1 }
        return leading.count
    }

    private static func sentences(_ text: String) -> [String] {
        text.replacing(/([.!?])\s+/) { "\($0.1)\n" }
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private static func prose(_ text: String) -> String {
        prose(sentences(text))
    }

    private static func prose(_ sentences: [String]) -> String {
        sentences
            .filter { sentence in
                let lower = sentence.lowercased()
                return !sentence.isEmpty && !boilerplate.contains { lower.contains($0) } && !(lower.contains("approve to") && lower.contains("deny"))
            }
            .joined(separator: " ")
    }

    private static func words(_ name: String) -> String {
        name.replacing(/([a-z0-9])([A-Z])/) { "\($0.1) \($0.2)" }
            .split(whereSeparator: { "_- ".contains($0) })
            .map { $0.lowercased() == "id" ? "ID" : $0.lowercased() }
            .joined(separator: " ")
    }

    private static func text(_ value: JSONValue) -> String {
        switch value {
        case .null: return ""
        case .bool(let flag): return flag ? "Yes" : "No"
        case .number(let number): return number == number.rounded() ? String(Int(number)) : String(number)
        case .string(let string):
            let clean = SendApproval.clean(string).trimmingCharacters(in: .whitespacesAndNewlines)
            return (try? Date(clean, strategy: .iso8601))?.formatted(date: .abbreviated, time: .shortened) ?? clean
        case .array(let items): return items.map(text).filter { !$0.isEmpty }.joined(separator: ", ")
        case .object(let fields):
            return fields.sorted { $0.key < $1.key }.map { "\(words($0.key).capitalized): \(text($0.value))" }.joined(separator: "\n")
        }
    }
}
