import Foundation

nonisolated struct ApprovalContent: Equatable, Sendable {
    struct Row: Equatable, Sendable {
        let label: String
        let value: String
    }

    struct Gate: Equatable, Sendable {
        let tool: String
        let server: String
    }

    enum Incomplete: Equatable, Sendable {
        case cutShort, unreadable
    }

    private(set) var gate: Gate?
    private(set) var isUntrusted = false
    private(set) var source = ""
    private(set) var question = ""
    private(set) var summary: String?
    private(set) var proposal: String?
    private(set) var proposalPrefix: String?
    private(set) var isCode = false
    private(set) var recipients: [Row] = []
    private(set) var when: String?
    private(set) var location: String?
    private(set) var note: String?
    private(set) var option: String?
    private(set) var settings: [String] = []
    private(set) var identifiers: [Row] = []
    private(set) var arguments: [Row] = []
    private(set) var isOpaque = false
    private(set) var hasHiddenArguments = false
    private(set) var incomplete: Incomplete?
    private(set) var fragment: String?
    private(set) var isEmpty = false

    var needsReview: Bool {
        incomplete != nil || isOpaque || hasHiddenArguments || (isCode && Self.isLong(proposal ?? ""))
    }

    var hasDetails: Bool {
        guard !needsReview, !isEmpty else { return false }
        return gate != nil || !settings.isEmpty || !identifiers.isEmpty || !arguments.isEmpty || (note.map { $0.count > 90 || $0.contains("\n") } ?? false)
    }

    var canAllow: Bool {
        incomplete == nil && !isEmpty
    }

    private static let editVerbs = ["update", "edit", "change", "patch", "modify"]
    private static let countVerbs = ["create", "add", "delete", "remove"] + editVerbs
    private static let acronyms: Set<String> = ["id", "sql", "api", "url", "uri", "html", "css", "json", "xml", "csv", "pdf", "ssh", "http", "https", "cli", "sdk", "ui", "ip"]
    private static let codeNames = ["query", "sql", "command", "script", "code"]
    private static let titleNames = ["summary", "title", "subject", "name"]
    private static let locationNames = ["location", "where", "venue", "address"]
    private static let noteNames = ["description", "notes", "note", "body", "message", "text", "content"]
    private static let dateNames = ["date", "when", "due"]
    private static let boilerplate = ["readonlyhint", "untrusted", "'trust:", "may modify external state"]

    init(command: String, description: String, actor: String = "", connectionTitle: (String) -> String? = { _ in nil }, subject: ApprovalSubject = .command, risk: String? = nil, locale: Locale = .current) {
        let described = Self.prose(description)
        guard subject == .command else {
            source = actor
            question = subject.title ?? ""
            proposal = subject.target
            option = subject.access ?? subject.host
            summary = [risk, described.isEmpty ? nil : described].compactMap { $0 }.first
            return
        }

        let isStructured = command.firstMatch(of: /^\s*(MCP tool|Tool) '[^']+'/) != nil
        let (fields, raw) = isStructured ? SendApproval.arguments(in: command) : (nil, nil)
        let head = isStructured ? command.range(of: "Arguments:").map { String(command[..<$0.lowerBound]) } ?? command : command
        let headSentences = Self.sentences(head)
        let named = isStructured ? headSentences.compactMap { sentence in
            sentence.firstMatch(of: /[Tt]ool '([^']+)'[^'\n]*'([^']+)'/).map { (sentence, Gate(tool: String($0.1), server: String($0.2))) }
        }.first : nil
        let trust = SendApproval.gate(of: command)
        let prose = Self.prose(headSentences.filter { $0 != named?.0 })
        let shell = command.trimmingCharacters(in: .whitespacesAndNewlines)
        let isShell = !isStructured && !shell.isEmpty

        gate = trust.map { Gate(tool: $0.tool, server: $0.server) } ?? named?.1
        isUntrusted = trust != nil
        incomplete = raw != nil && fields == nil ? (raw?.hasSuffix("[arguments truncated]") == true ? .cutShort : .unreadable) : nil
        fragment = incomplete == nil ? nil : raw.map(SendApproval.clean)
        let sentences = [isShell ? "" : prose, described].filter { !$0.isEmpty }
        summary = sentences.isEmpty ? nil : sentences.joined(separator: " ")
        source = gate.map { connectionTitle($0.server) ?? Self.words($0.server) } ?? (isShell ? String(localized: "Terminal") : actor)
        source = Self.sentence(source)

        var entries = (fields ?? [:]).sorted { $0.key < $1.key }.map { Entry(key: $0.key, name: Self.words($0.key).lowercased(), value: $0.value) }
        var used = Set<String>()
        func pick(_ names: [String], where usable: (JSONValue) -> Bool = { Self.isText($0) }) -> Entry? {
            let available = entries.filter { !used.contains($0.key) && usable($0.value) }
            let exact = names.compactMap { name in available.first { $0.name == name } }.first
            let suffix = names.compactMap { name in available.filter { $0.name.hasSuffix(" " + name) }.min { ($0.name.count, $0.key) < ($1.name.count, $1.key) } }.first
            guard let found = exact ?? suffix else { return nil }
            used.insert(found.key)
            return found
        }

        let toolWords = gate.map { Self.words($0.tool).lowercased().split(separator: " ").map(String.init) } ?? []
        let isEdit = toolWords.first.map(Self.editVerbs.contains) ?? false
        let nonIdentifiers = entries.filter { !Self.isIdentifier($0.name) }
        let isRename = isEdit && nonIdentifiers.count == 1 && Self.titleNames.contains { nonIdentifiers[0].name == $0 || nonIdentifiers[0].name.hasSuffix(" " + $0) }

        let codeEntry = pick(Self.codeNames)
        let titleEntry = codeEntry == nil ? pick(Self.titleNames) : nil
        let allDayEntry = entries.first { entry in
            guard case .bool = entry.value else { return false }
            return entry.name.contains("all day") || entry.name == "allday"
        }
        var isAllDay = false
        if case .bool(let flag) = allDayEntry?.value { isAllDay = flag }
        let startEntry = entries.first { Self.isBound($0.name, "start") && Self.date($0.value) != nil }
        let startStamp = startEntry.flatMap { Self.date($0.value) }
        let endEntry = startStamp.flatMap { start in
            entries.first { entry in
                guard Self.isBound(entry.name, "end"), let stamp = Self.date(entry.value) else { return false }
                return stamp.date > start.date || (stamp.date == start.date && (isAllDay || !stamp.hasTime))
            }
        }
        used.formUnion([startEntry, endEntry, startEntry == nil ? nil : allDayEntry].compactMap { $0?.key })
        let dateEntry = startEntry == nil ? pick(Self.dateNames) : nil
        let locationEntry = pick(Self.locationNames)
        let noteEntry = pick(Self.noteNames)
        let recipientEntries = [("to", "To"), ("cc", "Cc"), ("bcc", "Bcc"), ("attendees", "Attendees")].compactMap { name, label in
            pick([name], where: { !Self.text($0).isEmpty }).map { Row(label: label, value: Self.text($0.value)) }
        }

        let when = startStamp.map { Self.when(start: $0, end: endEntry.flatMap { Self.date($0.value) }, allDay: isAllDay, locale: locale) }
            ?? dateEntry.map { entry in Self.date(entry.value).map { Self.when(start: $0, end: nil, allDay: false, locale: locale) } ?? Self.verbatim(entry.value) }

        let availability = pick(["availability"])
        let notifications = pick(["notification level", "notifications", "send notifications", "send updates"], where: { $0 != .null })
        let reminders = pick(["use default reminders", "default reminders"], where: { if case .bool = $0 { true } else { false } })
        let notificationText = notifications.map { Self.notification($0.value) }
        var reminderText: String?
        if case .bool(let flag)? = reminders?.value { reminderText = flag ? String(localized: "Default reminders") : String(localized: "No default reminders") }

        let targetNoun = toolWords.dropFirst().last.map { $0 + " " }
        let identifierEntries = entries.filter { !used.contains($0.key) && Self.isIdentifier($0.name) && !Self.text($0.value).isEmpty }
            .sorted { ($0.name.hasPrefix(targetNoun ?? "-") ? 0 : 1, $0.key) < ($1.name.hasPrefix(targetNoun ?? "-") ? 0 : 1, $1.key) }
        used.formUnion(identifierEntries.map(\.key))
        entries.removeAll { used.contains($0.key) }

        let hasMeaning = codeEntry != nil || titleEntry != nil || !recipientEntries.isEmpty || when != nil || locationEntry != nil || noteEntry != nil
        let hasValue = entries.contains { !Self.text($0.value).isEmpty }
        let leadsWithLocation = isEdit && codeEntry == nil && titleEntry == nil && locationEntry != nil
        let leadsWithNote = !leadsWithLocation && codeEntry == nil && titleEntry == nil && noteEntry != nil

        isOpaque = !hasMeaning && hasValue
        hasHiddenArguments = !isOpaque && hasValue
        isCode = codeEntry != nil || isShell
        if isOpaque {
            proposal = String(localized: "\(fields?.count ?? 0) arguments")
        } else if isShell {
            proposal = Self.escaped(shell)
        } else if let codeEntry {
            proposal = Self.escaped(Self.verbatim(codeEntry.value))
        } else if let titleEntry {
            proposal = Self.verbatim(titleEntry.value)
            proposalPrefix = isEdit ? Self.editPrefix(titleEntry.name) : nil
        } else if leadsWithLocation, let locationEntry {
            proposal = Self.verbatim(locationEntry.value)
            proposalPrefix = String(localized: "New location")
        } else if leadsWithNote, let noteEntry {
            proposal = Self.verbatim(noteEntry.value)
        }
        recipients = recipientEntries
        self.when = when
        location = leadsWithLocation ? nil : locationEntry.map { Self.verbatim($0.value) }
        note = leadsWithNote ? nil : noteEntry.map { Self.verbatim($0.value) }
        option = isEdit ? notificationText : nil
        settings = [availability.map { Self.text($0.value, key: $0.name) }, isEdit ? nil : notificationText, reminderText].compactMap { $0 }
        identifiers = identifierEntries.map { Row(label: Self.sentence(Self.words($0.key)), value: Self.escaped(Self.text($0.value))) }
        arguments = entries.flatMap { Self.flatten($0.key, $0.value) }.map { Row(label: $0.0, value: $0.1) }

        let hasContent = isShell || hasMeaning || isOpaque || gate != nil || summary != nil || incomplete != nil
        isEmpty = !hasContent
        let tool = Self.sentence(toolWords.joined(separator: " "))
        question = Self.question(actor: actor, toolWords: toolWords, tool: tool, isShell: isShell, isRename: isRename, isEmpty: !hasContent, hasProse: gate == nil && !isShell && summary != nil)
    }

    private struct Entry {
        let key: String
        let name: String
        let value: JSONValue
    }

    private static func question(actor: String, toolWords: [String], tool: String, isShell: Bool, isRename: Bool, isEmpty: Bool, hasProse: Bool) -> String {
        if isEmpty { return String(localized: "Crew can\u{2019}t show what \(actor) requested.") }
        if isShell { return String(localized: "Allow \(actor) to run this command?") }
        if hasProse { return String(localized: "Allow this request from \(actor)?") }
        guard let verb = toolWords.first, toolWords.count == 2 else { return String(localized: "Allow \(actor) to run \u{201C}\(tool)\u{201D}?") }
        let noun = toolWords[1]
        if countVerbs.contains(verb), !noun.hasSuffix("s") || noun.hasSuffix("ss") {
            let article = "aeiou".contains(noun.prefix(1)) ? "an" : "a"
            if isRename && editVerbs.contains(verb) { return String(localized: "Allow \(actor) to rename \(article) \(noun)?") }
            return String(localized: "Allow \(actor) to \(verb) \(article) \(noun)?")
        }
        if ["execute", "run"].contains(verb), acronyms.contains(noun) {
            return String(localized: "Allow \(actor) to \(verb) \(noun.uppercased())?")
        }
        return String(localized: "Allow \(actor) to run \u{201C}\(tool)\u{201D}?")
    }

    private static func isLong(_ code: String) -> Bool {
        code.count > 240 || code.split(separator: "\n", omittingEmptySubsequences: false).count > 4
    }

    private static func isText(_ value: JSONValue) -> Bool {
        guard case .string(let string) = value else { return false }
        return !SendApproval.clean(string).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isIdentifier(_ name: String) -> Bool {
        name == "id" || name.hasSuffix(" id")
    }

    private static func isBound(_ name: String, _ bound: String) -> Bool {
        name == bound || name.hasPrefix(bound + " ") || name.hasSuffix(" " + bound)
    }

    private static func sentence(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    private static func editPrefix(_ name: String) -> String {
        if name.hasSuffix("subject") { return String(localized: "New subject") }
        if name.hasSuffix("name") { return String(localized: "New name") }
        return String(localized: "New title")
    }

    private static func notification(_ value: JSONValue) -> String {
        let text = text(value).lowercased()
        if ["none", "no", "false", "off"].contains(text) { return String(localized: "No notifications") }
        if ["yes", "true", "on"].contains(text) { return String(localized: "Notifications on") }
        return String(localized: "Notifications: \(text)")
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
                return !sentence.isEmpty && !boilerplate.contains { lower.contains($0) } && !(lower.contains("approve to") && (lower.contains("deny") || lower.contains("once")))
            }
            .joined(separator: " ")
    }

    private static func words(_ name: String) -> String {
        SendApproval.clean(name)
            .replacing(/([a-z0-9])([A-Z])/) { "\($0.1) \($0.2)" }
            .split(whereSeparator: { "_- ".contains($0) })
            .map { acronyms.contains($0.lowercased()) ? $0.uppercased() : $0.lowercased() }
            .joined(separator: " ")
    }

    private static func verbatim(_ value: JSONValue) -> String {
        guard case .string(let string) = value else { return text(value) }
        return SendApproval.clean(string).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func escaped(_ text: String) -> String {
        text.unicodeScalars.map { scalar in
            let hidden = scalar != "\n" && scalar != "\t" && [.control, .format].contains(scalar.properties.generalCategory)
            return hidden ? "\\u{" + String(scalar.value, radix: 16, uppercase: true) + "}" : String(scalar)
        }.joined()
    }

    private static func flatten(_ path: String, _ value: JSONValue) -> [(String, String)] {
        switch value {
        case .null: [(path, "null")]
        case .bool(let flag): [(path, flag ? "true" : "false")]
        case .number: [(path, text(value))]
        case .string(let string): [(path, string.isEmpty ? "\"\"" : escaped(string))]
        case .array(let items): items.isEmpty ? [(path, "[]")] : items.enumerated().flatMap { flatten("\(path)[\($0.offset)]", $0.element) }
        case .object(let fields): fields.isEmpty ? [(path, "{}")] : fields.sorted { $0.key < $1.key }.flatMap { flatten(path + "." + $0.key, $0.value) }
        }
    }

    private static func text(_ value: JSONValue, key: String = "") -> String {
        switch value {
        case .null: return ""
        case .bool(let flag): return flag ? String(localized: "Yes") : String(localized: "No")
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
