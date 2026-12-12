import Foundation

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
        let gate = SendApproval.gate(of: command).map { Gate(tool: $0.tool, server: $0.server) }
        let prose = Self.prose(head)

        self.gate = gate
        self.isCutShort = raw != nil && fields == nil
        self.rawArguments = fields == nil ? raw.map(SendApproval.clean) : nil
        self.code = gate == nil && raw == nil && !prose.isEmpty ? head.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        let summary = [code == nil ? prose : "", Self.prose(description)].filter { !$0.isEmpty }.joined(separator: " ")
        self.summary = summary.isEmpty ? nil : summary
        self.rows = (fields ?? [:]).sorted { $0.key < $1.key }.compactMap { key, value in
            let text = Self.text(value)
            let label = Self.words(key)
            return text.isEmpty ? nil : Row(label: label.prefix(1).uppercased() + label.dropFirst(), value: text)
        }
    }

    private static func prose(_ text: String) -> String {
        text.replacing(/([.!?])\s+/) { "\($0.1)\n" }
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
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
