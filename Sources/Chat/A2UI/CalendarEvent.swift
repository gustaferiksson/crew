import A2UICore
import Foundation

struct CalendarEvent {
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let location: String?
    let notes: String?

    init?(node: Node) {
        guard let title = node.string(for: "title"), let start = node.string(for: "start").flatMap(Self.date) else { return nil }
        let isAllDay = node.bool(for: "allDay") == true
        self.title = title
        self.start = start
        self.isAllDay = isAllDay
        end = node.string(for: "end").flatMap(Self.date).flatMap { $0 > start ? $0 : nil } ?? start.addingTimeInterval(isAllDay ? 86_400 : 3_600)
        location = node.string(for: "location")
        notes = node.string(for: "notes")
    }

    var ics: String {
        let stamp = Self.compact(Date.now.formatted(Self.utc))
        let when = isAllDay
            ? ["DTSTART;VALUE=DATE:\(Self.compact(start.formatted(Self.day)))", "DTEND;VALUE=DATE:\(Self.compact(max(end, start.addingTimeInterval(86_400)).formatted(Self.day)))"]
            : ["DTSTART:\(Self.compact(start.formatted(Self.utc)))", "DTEND:\(Self.compact(end.formatted(Self.utc)))"]
        let lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Crew//EN", "BEGIN:VEVENT", "UID:\(UUID().uuidString)@crew", "DTSTAMP:\(stamp)"]
            + when
            + ["SUMMARY:\(Self.escaped(title))"]
            + [location.map { "LOCATION:\(Self.escaped($0))" }, notes.map { "DESCRIPTION:\(Self.escaped($0))" }].compactMap { $0 }
            + ["END:VEVENT", "END:VCALENDAR"]
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    private static let utc = Date.ISO8601FormatStyle()
    private static let day = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()

    private static func compact(_ iso: String) -> String {
        iso.replacing(/[-:]/, with: "")
    }

    private static func escaped(_ text: String) -> String {
        text.replacing("\\", with: "\\\\").replacing(";", with: "\\;").replacing(",", with: "\\,").replacing(/\r?\n/, with: "\\n")
    }

    private static func date(_ text: String) -> Date? {
        if let date = try? Date(text, strategy: .iso8601) { return date }
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }
}