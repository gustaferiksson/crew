import Foundation
import Testing

private func event(_ properties: String) throws -> CalendarEvent? {
    let model = try surface("""
    [{"version": "v0.9", "createSurface": {"surfaceId": "s", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
     {"version": "v0.9", "updateComponents": {"surfaceId": "s", "components": [{"id": "root", "component": "AddToCalendar", \(properties)}]}}]
    """)
    return model.rootNode.flatMap(CalendarEvent.init(node:))
}

@MainActor @Test func anAddToCalendarBlockBecomesAnIcsEventWithEscapedTextAndUtcTimes() throws {
    let event = try #require(try event(#""title": "Dinner, with Anna; bring wine", "start": "2026-12-04T19:30:00+01:00", "location": "Tegnérgatan 16""#))
    let lines = event.ics.split(separator: "\r\n").map(String.init)

    #expect(lines.contains("SUMMARY:Dinner\\, with Anna\\; bring wine"))
    #expect(lines.contains("DTSTART:20261204T183000Z"))
    #expect(lines.contains("DTEND:20261204T193000Z"), "no end means one hour")
    #expect(lines.first == "BEGIN:VCALENDAR" && lines.last == "END:VCALENDAR")
}

@MainActor @Test func anAllDayEventUsesDatesAndABadStartDrawsNothing() throws {
    let allDay = try #require(try event(#""title": "Midsommar", "start": "2027-06-25", "allDay": true"#))

    #expect(allDay.ics.contains("DTSTART;VALUE=DATE:20270625"))
    #expect(allDay.ics.contains("DTEND;VALUE=DATE:20270626"))
    #expect(try event(#""title": "Soon", "start": "next friday""#) == nil)
}
