import Foundation
import Testing

private let gateCommand = "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n{\n  \"calendarId\": \"cal@example.com\",\n  \"event_id\": \"evt_1\",\n  \"summary\": \"Dinner\",\n  \"attendees\": [\"a@example.com\", \"b@example.com\"],\n  \"options\": {\"notify\": true, \"retentionDays\": 30},\n  \"notes\": null,\n  \"location\": \"\"\n}"
private let gateDescription = "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'update_event' once, for this session, or always, or deny to block it."

@Test func anMcpTrustGateReadsAsAToolAndLabelledRowsWithoutBoilerplate() {
    let content = ApprovalContent(command: gateCommand, description: gateDescription)
    #expect(content.gate == .init(tool: "update_event", server: "calendar") && content.action == "update event")
    #expect(content.summary == nil && content.code == nil)
    #expect(content.headline == nil && content.isChange)
    #expect(content.rows == [
        .init(label: "Summary", value: "Dinner"),
        .init(label: "Attendees", value: "a@example.com, b@example.com"),
    ])
    #expect(content.details == [
        .init(label: "Options", value: "Notify: Yes\nRetention Days: 30"),
        .init(label: "Calendar ID", value: "cal@example.com"),
        .init(label: "Event ID", value: "evt_1"),
    ])
    #expect(!content.isCutShort && content.rawArguments == nil)
}

@Test func anUnfamiliarToolWithArgumentsGetsItsProseAndRowsToo() {
    let content = ApprovalContent(command: "Tool 'archive_thread' wants to run on 'notes'.\n\nArguments:\n{\"threadId\": \"t1\"}", description: "Approve to run 'archive_thread' once, or deny. Archives the thread.")
    #expect(content.gate == .init(tool: "archive_thread", server: "notes") && content.action == "archive thread" && content.code == nil)
    #expect(content.summary == "Archives the thread.")
    #expect(content.headline == nil && content.details.isEmpty)
    #expect(content.rows == [.init(label: "Thread ID", value: "t1")])
}

@Test func argumentsCutByHermesStayAsMarkedText() {
    let content = ApprovalContent(command: "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run. x\n\nArguments:\n{\n  \"summary\": \"Din\n... [arguments truncated]", description: "")
    #expect(content.isCutShort && content.rows.isEmpty && content.rawArguments?.hasSuffix("[arguments truncated]") == true)
}

@Test func aPlainCommandStaysTheCodeWithItsDescription() {
    let content = ApprovalContent(command: "rm -rf build", description: "recursive delete")
    #expect(content.code == "rm -rf build" && content.summary == "recursive delete" && content.gate == nil && content.rows.isEmpty)
}

@Test func aGenericMcpGateOffersOnlyOnceAndDeny() {
    let request = ApprovalRequest(id: "p1", command: gateCommand, description: "", toolName: nil, choices: [.once, .session, .always, .deny])
    #expect(request.offers(.once) && request.offers(.deny) && !request.offers(.session) && !request.offers(.always))
}

@Test func rowsLeadWithWhatItIsThenWhenAndWhereAndEndWithIdentifiers() {
    let command = "x\n\nArguments:\n{\"eventId\": \"e1\", \"end\": \"late\", \"zeta\": \"z\", \"description\": \"" + String(repeating: "long ", count: 30) + "\", \"location\": \"Hall\", \"start\": \"early\", \"summary\": \"Dinner\", \"alpha\": \"a\"}"
    let labels = ApprovalContent(command: command, description: "").rows.map(\.label)
    #expect(labels == ["Start", "End", "Location", "Description"])
}

private let gb = Locale(identifier: "en_GB")

private func approval(_ arguments: String, tool: String = "create_event") -> ApprovalContent {
    ApprovalContent(command: "MCP tool '\(tool)' on UNTRUSTED server 'calendar' wants to run.\n\nArguments:\n" + arguments, description: "", locale: gb)
}

@Test func anAllDayEventReadsAsHeadlineAndOneDateWithItsEnumsAndIdsInDetails() {
    let content = approval(#"""
    {"summary": "Stäm av Tre Små Rum: fri avbokning", "all_day": true, "availability": "AVAILABILITY_FREE", "end_time": "2027-05-14T00:00:00", "notification_level": "NONE", "start_time": "2027-05-13T00:00:00", "use_default_reminders": true, "description": "Boka om.", "calendar_id": "cal_1@group.example.com"}
    """#)
    #expect(content.headline == "Stäm av Tre Små Rum: fri avbokning")
    #expect(content.rows.map(\.label) == ["When", "Description"])
    #expect(content.rows.first?.value == "Thu, 13 May 2027")
    #expect(content.details.map(\.label) == ["Availability", "Notification level", "Use default reminders", "Calendar ID"])
    #expect(content.details.map(\.value) == ["Free", "None", "Yes", "cal_1@group.example.com"])
}

@Test func aTimedEventShowsTheDateOnceWithATimeRange() {
    let content = approval(#"{"title": "Dinner", "start": "2027-05-13T14:00:00", "end": "2027-05-13T15:00:00"}"#)
    #expect(content.headline == "Dinner" && content.rows.count == 1 && content.details.isEmpty)
    let when = content.rows.first?.value ?? ""
    #expect(when.hasPrefix("Thu, 13 May 2027, 14:00") && when.hasSuffix("15:00") && when.filter { $0 == "7" }.count == 1)
}

@Test func anAllDayRangeEndsOnItsLastDayAndDateOnlyValuesWork() {
    let content = approval(#"{"event_title": "Trip", "start_date": "2027-05-13", "end_date": "2027-05-16"}"#)
    #expect(content.headline == "Trip")
    #expect(content.rows.first?.value == "Thu, 13 May 2027 \u{2013} Sat, 15 May 2027")
}

@Test func anUpdateWithoutAHeadlineShowsTheChangedFieldsAndFoldsTheIds() {
    let content = approval(#"{"location": "Trosa stadskyrka, Trosa", "notification_level": "NONE", "description": "Lång text.", "calendar_id": "cal_1", "event_id": "evt_1"}"#)
    #expect(content.headline == nil)
    #expect(content.rows.map(\.label) == ["Location", "Description"])
    #expect(content.details.map(\.label) == ["Notification level", "Calendar ID", "Event ID"])
}

@Test func anUpdateWithOnlyASummaryShowsItAsAChangeNotAHeadline() {
    let content = approval(#"{"summary": "Stäm av Tre Små Rum: fri avbokning till 20 maj kl. 18.00", "calendar_id": "cal_1@group.example.com", "event_id": "evt_1"}"#, tool: "update_event")
    #expect(content.headline == nil && content.isChange)
    #expect(content.rows == [.init(label: "Summary", value: "Stäm av Tre Små Rum: fri avbokning till 20 maj kl. 18.00")])
    #expect(content.details.map(\.label) == ["Calendar ID", "Event ID"])
}

@Test func aCreateKeepsItsHeadlineAndIsNotAChange() {
    let content = approval(#"{"summary": "Dinner", "event_id": "evt_1"}"#)
    #expect(content.headline == "Dinner" && !content.isChange)
}
