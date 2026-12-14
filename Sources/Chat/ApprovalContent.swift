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
    let headline: String?
    let isChange: Bool
    let rows: [Row]
    let details: [Row]
    let isCutShort: Bool
    let rawArguments: String?

    var action: String? {
        gate.map { Self.words($0.tool).lowercased() }
    }

    init(command: String, description: String, locale: Locale = .current) {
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

        let isUpdate = gate.map { Self.words($0.tool).lowercased().split(separator: " ").contains { Self.updateWords.contains(String($0)) } } ?? false
        let entries = (fields ?? [:]).map { Entry(key: $0.key, name: Self.words($0.key).lowercased(), value: $0.value) }
        let headlineEntry = isUpdate ? nil : Self.headlineNames
            .flatMap { name in entries.filter { $0.name == name || $0.name.hasSuffix(" " + name) }.sorted { ($0.name.count, $0.key) < ($1.name.count, $1.key) } }
            .first { entry in
                guard case .string = entry.value else { return false }
                return !Self.text(entry.value).isEmpty
            }
        let startEntry = entries.first { Self.isBound($0.name, "start") && Self.date($0.value) != nil }
        let endEntry = startEntry == nil ? nil : entries.first { Self.isBound($0.name, "end") && Self.date($0.value) != nil }
        let allDayEntry = startEntry == nil ? nil : entries.first { entry in
            guard case .bool = entry.value else { return false }
            return entry.name.contains("all day") || entry.name == "allday"
        }
        var allDayFlag = false
        if case .bool(let flag) = allDayEntry?.value { allDayFlag = flag }
        let consumed = Set([headlineEntry, startEntry, endEntry, allDayEntry].compactMap { $0?.key })
        let whenText = startEntry.flatMap { Self.date($0.value) }.flatMap {
            Self.when(start: $0, end: endEntry.flatMap { Self.date($0.value) }, allDay: allDayFlag, locale: locale)
        }

        let ranked = entries.filter { !consumed.contains($0.key) }.sorted {
            Self.rank($0.key, $0.value) == Self.rank($1.key, $1.value) ? $0.key < $1.key : Self.rank($0.key, $0.value) < Self.rank($1.key, $1.value)
        }
        let all = ranked.compactMap { entry -> Shown? in
            let text = Self.text(entry.value, key: entry.name)
            guard !text.isEmpty else { return nil }
            let label = Self.words(entry.key)
            let isPrimary = (isUpdate ? Self.primaryNames + Self.headlineNames : Self.primaryNames).contains { entry.name == $0 || entry.name.hasSuffix(" " + $0) }
                || (isUpdate && Self.headlineNames.contains { entry.name == $0 || entry.name.hasSuffix(" " + $0) })
            return Shown(row: Row(label: label.prefix(1).uppercased() + label.dropFirst(), value: text), isPrimary: isPrimary)
        }
        let whenRow = whenText.map { Row(label: String(localized: "When"), value: $0) }
        let hasPrimary = headlineEntry != nil || whenRow != nil || all.contains { $0.isPrimary }

        self.isChange = isUpdate && hasPrimary
        self.headline = headlineEntry.map { Self.text($0.value) }
        self.rows = (whenRow.map { [$0] } ?? []) + all.filter { $0.isPrimary || !hasPrimary }.map { $0.row }
        self.details = hasPrimary ? all.filter { !$0.isPrimary }.map { $0.row } : []
    }

    private struct Shown {
        let row: Row
        let isPrimary: Bool
    }

    private struct Entry {
        let key: String
        let name: String
        let value: JSONValue
    }

    private static let updateWords = ["update", "edit", "patch", "modify", "rename", "set", "change"]
    private static let headlineNames = ["summary", "title", "subject", "name"]
    private static let primaryNames = ["to", "cc", "bcc", "recipient", "recipients", "attendees", "from", "date", "when", "due", "location", "where", "venue", "address", "description", "notes", "body", "message", "text", "content", "start", "end"]

    private static func isBound(_ name: String, _ bound: String) -> Bool {
        name == bound || name.hasPrefix(bound + " ") || name.hasSuffix(" " + bound)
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

    private static func text(_ value: JSONValue, key: String = "") -> String {
        switch value {
        case .null: return ""
        case .bool(let flag): return flag ? "Yes" : "No"
        case .number(let number): return number == number.rounded() ? String(Int(number)) : String(number)
        case .string(let string):
            let clean = SendApproval.clean(string).trimmingCharacters(in: .whitespacesAndNewlines)
            if let parsed = date(clean) { return parsed.hasTime ? parsed.date.formatted(date: .abbreviated, time: .shortened) : parsed.date.formatted(date: .abbreviated, time: .omitted) }
            return enumText(clean, key: key) ?? clean
        case .array(let items): return items.map { text($0) }.filter { !$0.isEmpty }.joined(separator: ", ")
        case .object(let fields):
            return fields.sorted { $0.key < $1.key }.map { "\(words($0.key).capitalized): \(text($0.value, key: words($0.key).lowercased()))" }.joined(separator: "\n")
        }
    }
}
