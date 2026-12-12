import Testing

private let gateCommand = "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n{\n  \"calendarId\": \"cal@example.com\",\n  \"event_id\": \"evt_1\",\n  \"summary\": \"Dinner\",\n  \"attendees\": [\"a@example.com\", \"b@example.com\"],\n  \"options\": {\"notify\": true, \"retentionDays\": 30},\n  \"notes\": null,\n  \"location\": \"\"\n}"
private let gateDescription = "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'update_event' once, for this session, or always, or deny to block it."

@Test func anMcpTrustGateReadsAsAToolAndLabelledRowsWithoutBoilerplate() {
    let content = ApprovalContent(command: gateCommand, description: gateDescription)
    #expect(content.gate == .init(tool: "update_event", server: "calendar") && content.action == "update event")
    #expect(content.summary == nil && content.code == nil)
    #expect(content.rows == [
        .init(label: "Summary", value: "Dinner"),
        .init(label: "Attendees", value: "a@example.com, b@example.com"),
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
    #expect(labels == ["Summary", "Start", "End", "Location", "Alpha", "Zeta", "Description", "Event ID"])
}
