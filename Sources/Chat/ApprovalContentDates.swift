import Foundation

nonisolated extension ApprovalContent {
    typealias Stamp = (date: Date, hasTime: Bool)

    static func date(_ value: JSONValue) -> Stamp? {
        guard case .string(let string) = value else { return nil }
        return date(string.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    static func date(_ string: String) -> Stamp? {
        if let date = try? Date(string, strategy: .iso8601) { return (date, true) }
        if let date = try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return (date, true) }
        let local = Date.ISO8601FormatStyle(timeZone: .current)
        if let date = try? Date(string, strategy: local.year().month().day().time(includingFractionalSeconds: false)) { return (date, true) }
        if let date = try? Date(string, strategy: local.year().month().day().time(includingFractionalSeconds: true)) { return (date, true) }
        if let date = try? Date(string, strategy: local.year().month().day()) { return (date, false) }
        return nil
    }

    static func when(start: Stamp, end: Stamp?, allDay: Bool, locale: Locale) -> String {
        let calendar = Calendar.current
        let day = Date.FormatStyle(locale: locale).weekday(.abbreviated).day().month(.abbreviated).year()
        let dayTime = day.hour().minute()
        let isMidnight = { (stamp: Stamp) in calendar.startOfDay(for: stamp.date) == stamp.date }
        let spansDays = end.map { $0.date > start.date } ?? false
        let isAllDay = allDay || (!start.hasTime && (end.map { !$0.hasTime } ?? true)) || (spansDays && isMidnight(start) && end.map(isMidnight) == true)

        if isAllDay {
            let allDayLabel = String(localized: "All day")
            let last = end.map { calendar.date(byAdding: .day, value: -1, to: $0.date) ?? $0.date }
            guard let last, last > start.date, !calendar.isDate(last, inSameDayAs: start.date) else { return "\(start.date.formatted(day)) \u{00B7} \(allDayLabel)" }
            return "\(start.date.formatted(day)) \u{2013} \(last.formatted(day)) \u{00B7} \(allDayLabel)"
        }
        guard let end, end.date > start.date else { return start.date.formatted(dayTime) }
        guard calendar.isDate(start.date, inSameDayAs: end.date) else { return "\(start.date.formatted(dayTime)) \u{2013} \(end.date.formatted(dayTime))" }
        return "\(start.date.formatted(day)), \((start.date..<end.date).formatted(Date.IntervalFormatStyle(locale: locale).hour().minute()))"
    }

    static func enumText(_ string: String, key: String) -> String? {
        guard string.wholeMatch(of: /[A-Z][A-Z0-9]*(_[A-Z0-9]+)*/) != nil, string.contains("_") || string.count >= 4 else { return nil }
        let parts = string.lowercased().split(separator: "_").map(String.init)
        let keyParts = key.split(separator: " ").map(String.init)
        let shown = parts.count > keyParts.count && Array(parts.prefix(keyParts.count)) == keyParts ? Array(parts.dropFirst(keyParts.count)) : parts
        let text = shown.joined(separator: " ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
