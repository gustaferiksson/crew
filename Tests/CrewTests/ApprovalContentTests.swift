import Foundation
import Testing

private let gb = Locale(identifier: "en_GB")
private let title = "Stäm av Tre Små Rum i Trosa: fri avbokning till 20 maj kl. 18.00"
private let eventID = "_68sj0dhi890jgba28coj8b9k8h1kcba1890jiba164rjce9o84pj0hi58k"
private let calendarID = "c_q61r4hkh51ij950fui54d4pch4@group.calendar.google.com"
private let trustNote = "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'update_event' once, for this session, or always, or deny to block it."

private func gate(_ tool: String, _ server: String, _ arguments: String, description: String = trustNote) -> ApprovalContent {
    let header = "MCP tool '\(tool)' on UNTRUSTED server '\(server)' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n"
    return ApprovalContent(command: header + arguments, description: description, actor: "Vera", locale: gb)
}

@Test func renamingAnEventAsksAboutTheNewTitleAndKeepsTheIdsInDetails() {
    let content = gate("update_event", "calendar", #"{"calendar_id": "\#(calendarID)", "event_id": "\#(eventID)", "summary": "\#(title)"}"#)
    #expect(content.source == "Calendar" && content.question == "Allow Vera to rename an event?")
    #expect(content.proposalPrefix == "New title" && content.proposal == title)
    #expect(content.summary == nil && content.when == nil && content.note == nil)
    #expect(content.identifiers == [.init(label: "Event ID", value: eventID), .init(label: "Calendar ID", value: calendarID)])
    #expect(content.hasDetails && !content.needsReview && content.canAllow)
}

@Test func creatingAnAllDayEventShowsTheTitleOneDateAndTheNoteWhileSettingsWaitInDetails() {
    let note = "En vecka kvar till sista tid för fri avbokning. Behålla rummet för Fredrik och Vendelas bröllop 22–23 maj? Efter 20 maj kl. 18.00 kostar avbokning hela beloppet, 1 990 kr."
    let content = gate("create_event", "calendar", #"{"summary": "\#(title)", "all_day": true, "availability": "AVAILABILITY_FREE", "start_time": "2027-05-13T00:00:00", "end_time": "2027-05-14T00:00:00", "notification_level": "NONE", "use_default_reminders": true, "description": "\#(note)", "calendar_id": "\#(calendarID)"}"#)
    #expect(content.question == "Allow Vera to create an event?" && content.proposalPrefix == nil && content.proposal == title)
    #expect(content.when?.contains("13 May 2027") == true && content.when?.hasSuffix(" \u{00B7} All day") == true && content.when?.contains("14 May") == false)
    #expect(content.note == note && content.option == nil)
    #expect(content.settings == ["Free", "No notifications", "Default reminders"])
    #expect(content.identifiers == [.init(label: "Calendar ID", value: calendarID)])
    #expect(content.hasDetails && !content.needsReview)
}

@Test func updatingALocationLeadsWithTheNewLocationThenTheNoteAndTheNotificationChoice() {
    let content = gate("update_event", "calendar", #"{"calendar_id": "\#(calendarID)", "event_id": "\#(eventID)", "location": "Trosa stadskyrka, Trosa", "description": "Vigsel kl. 12.30 i Trosa stadskyrka.", "notification_level": "NONE"}"#)
    #expect(content.question == "Allow Vera to update an event?")
    #expect(content.proposalPrefix == "New location" && content.proposal == "Trosa stadskyrka, Trosa" && content.location == nil)
    #expect(content.note == "Vigsel kl. 12.30 i Trosa stadskyrka." && content.option == "No notifications" && content.settings.isEmpty)
    #expect(!content.needsReview)
}

@Test func aQueryReadsAsTheSqlItWouldRunInTheServersName() {
    let sql = "UPDATE subscriptions SET plan = 'pro' WHERE customer_id = 4821;"
    let content = gate("execute_sql", "postgres", #"{"query": "\#(sql)"}"#)
    #expect(content.source == "Postgres" && content.question == "Allow Vera to execute SQL?")
    #expect(content.isCode && content.proposal == sql && content.hasDetails && !content.needsReview)
}

@Test func aCompleteShellCommandStaysVerbatimUnderTerminalWithNothingMoreToShow() {
    let content = ApprovalContent(command: "rm -rf build/ && git push --force", description: "", actor: "Vera", locale: gb)
    #expect(content.source == "Terminal" && content.question == "Allow Vera to run this command?")
    #expect(content.isCode && content.proposal == "rm -rf build/ && git push --force" && content.gate == nil)
    #expect(!content.hasDetails && !content.needsReview)
}

@Test func argumentsWithNothingMeaningfulReadAsACountAndAskForAReview() {
    let content = gate("sync_batch", "atlas", #"{"alpha": "q7", "delta": 14, "kappa": "r2", "omega": "03b", "zeta": "px"}"#)
    #expect(content.source == "Atlas" && content.question == "Allow Vera to run \u{201C}Sync batch\u{201D}?")
    #expect(content.proposal == "5 arguments" && content.isOpaque && content.needsReview && !content.hasDetails)
    #expect(content.arguments.map(\.label) == ["alpha", "delta", "kappa", "omega", "zeta"] && content.arguments[1].value == "14")
}

@Test func anExtraArgumentTheCardCannotPlaceForcesAReviewInsteadOfHidingIt() {
    let content = gate("create_event", "calendar", #"{"summary": "Dinner", "visibility": "private"}"#)
    #expect(content.proposal == "Dinner" && content.hasHiddenArguments && content.needsReview)
    #expect(content.arguments == [.init(label: "visibility", value: "private")])
}

@Test func anExplicitlyEmptyObjectNeedsNoCountAndNoReview() {
    let content = gate("list_events", "calendar", "{}")
    #expect(content.proposal == nil && !content.isOpaque && !content.needsReview && content.canAllow)
}

@Test func argumentsCutByHermesAreInertTextThatCannotBeAllowed() {
    let content = gate("update_event", "calendar", "{\n  \"summary\": \"Din\n... [arguments truncated]")
    #expect(content.incomplete == .cutShort && content.needsReview && !content.canAllow)
    #expect(content.fragment?.hasSuffix("[arguments truncated]") == true)
}

@Test func anArgumentsWordInsideAShellLiteralIsNotAMarker() {
    let content = ApprovalContent(command: "echo \"Arguments: {\\\"a\\\": 1}\"", description: "", actor: "Vera")
    #expect(content.isCode && content.proposal == "echo \"Arguments: {\\\"a\\\": 1}\"" && content.incomplete == nil)
}

@Test func nothingUsableMeansCrewSaysSoAndOnlyDenyIsLeft() {
    let content = ApprovalContent(command: "", description: "", actor: "Vera")
    #expect(content.isEmpty && !content.canAllow && content.question == "Crew can\u{2019}t show what Vera requested.")
}

@Test func hermesBoilerplateAndItsApproveSentenceAreDroppedButGenuineProseStays() {
    let content = gate("archive_thread", "notes", #"{"thread_id": "t1"}"#, description: "Approve to run 'archive_thread' once, for this session, or always, or deny. Archives the thread.")
    #expect(content.summary == "Archives the thread.")
}

@Test func hiddenControlCharactersInCodeAreEscaped() {
    let content = ApprovalContent(command: "ls\u{202E}x", description: "", actor: "Vera")
    #expect(content.proposal == "ls\\u{202E}x")
}

@Test func aTimedEventShowsTheDateOnceWithATimeRange() {
    let content = gate("create_event", "calendar", #"{"title": "Dinner", "start": "2027-05-13T14:00:00", "end": "2027-05-13T15:00:00"}"#)
    let when = content.when ?? ""
    #expect(content.proposal == "Dinner" && when.contains("13 May 2027") && when.contains("14:00") && when.hasSuffix("15:00") && when.filter { $0 == "7" }.count == 1)
}

@Test func anAllDayRangeEndsOnItsLastDayAndDateOnlyValuesWork() {
    let content = gate("create_event", "calendar", #"{"event_title": "Trip", "start_date": "2027-05-13", "end_date": "2027-05-16"}"#)
    #expect(content.proposal == "Trip")
    #expect(content.when?.contains("13 May 2027") == true && content.when?.contains("15 May 2027") == true && content.when?.hasSuffix("All day") == true)
}

@Test func anEndThatIsNotAfterTheStartIsKeptInReviewNotDroppedSilently() {
    let content = gate("create_event", "calendar", #"{"title": "Dinner", "start": "2027-05-13T14:00:00", "end": "2027-05-13T13:00:00"}"#)
    #expect(content.hasHiddenArguments && content.needsReview)
}

@Test func aGenericMcpGateOffersOnlyOnceAndDeny() {
    let command = "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run.\n\nArguments:\n{}"
    let request = ApprovalRequest(id: "p1", command: command, description: "", toolName: nil, choices: [.once, .session, .always, .deny])
    #expect(request.offers(.once) && request.offers(.deny) && !request.offers(.session) && !request.offers(.always))
}
