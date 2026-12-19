import Foundation

extension ChatFixture {
    private static let eventTitle = "Stäm av Tre Små Rum i Trosa: fri avbokning till 20 maj kl. 18.00"
    private static let eventID = "_68sj0dhi890jgba28coj8b9k8h1kcba1890jiba164rjce9o84pj0hi58k"
    private static let calendarID = "c_q61r4hkh51ij950fui54d4pch4@group.calendar.google.com"

    static func eventApproval(_ fixture: ChatFixture) -> PendingRequest? {
        let calendar = Self.gate("update_event", "calendar")
        let arguments: (String, String)? = switch fixture {
        case .approvalRename:
            (calendar, #"{"calendar_id": "\#(calendarID)", "event_id": "\#(eventID)", "summary": "\#(eventTitle)"}"#)
        case .approvalCreate, .approvalDetails:
            (Self.gate("create_event", "calendar"), #"{"summary": "\#(eventTitle)", "all_day": true, "availability": "AVAILABILITY_FREE", "start_time": "2027-05-13T00:00:00", "end_time": "2027-05-14T00:00:00", "notification_level": "NONE", "use_default_reminders": true, "description": "En vecka kvar till sista tid för fri avbokning. Behålla rummet för Fredrik och Vendelas bröllop 22–23 maj? Efter 20 maj kl. 18.00 kostar avbokning hela beloppet, 1 990 kr. Om ni behåller rummet: stäm av bagage och nyckel med Tre Små Rum på 0156-121 51.", "calendar_id": "\#(calendarID)"}"#)
        case .approvalUpdate:
            (calendar, #"{"calendar_id": "\#(calendarID)", "event_id": "\#(eventID)", "location": "Trosa stadskyrka, Trosa", "description": "Vigsel kl. 12.30 i Trosa stadskyrka. Därefter bröllopsfest på Fina Fisken, Fiskargatan 12, Trosa.", "notification_level": "NONE"}"#)
        case .approvalSQL:
            (Self.gate("execute_sql", "postgres"), #"{"query": "UPDATE subscriptions SET plan = 'pro' WHERE customer_id = 4821;"}"#)
        case .approvalOpaque:
            (Self.gate("sync_batch", "atlas"), #"{"alpha": "q7", "delta": 14, "kappa": "r2", "omega": "03b", "zeta": "px"}"#)
        default:
            nil
        }
        if fixture == .approvalCommand {
            return .approval(ApprovalRequest(id: "prompt-2d4f6a8c0e11", command: "rm -rf build/ && git push --force", description: "", toolName: "terminal", choices: [.once, .session, .always, .deny], requester: "Vera", endsAt: .now.addingTimeInterval(210)))
        }
        guard let arguments else { return nil }
        return .approval(ApprovalRequest(
            id: "prompt-4e6a8c0e2f13", command: arguments.0 + arguments.1,
            description: "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'tool' once, for this session, or always, or deny to block it.",
            toolName: nil, choices: [.once, .session, .always, .deny], requester: "Vera"
        ))
    }

    private static func gate(_ tool: String, _ server: String) -> String {
        "MCP tool '\(tool)' on UNTRUSTED server '\(server)' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n"
    }
}
