import Foundation

extension ChatFixture {
    static func updateApproval() -> PendingRequest {
        let command = "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n" + #"""
        {"summary": "Check in with the guesthouse: free cancellation until 20 May, 6 pm", "calendar_id": "family-0a1b2c3d4e@group.calendar.example.com", "event_id": "ev0a1b2c3d4e5f6a7b8c"}
        """#
        return .approval(ApprovalRequest(
            id: "prompt-5e4d3c2b1a09", command: command, description: "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'update_event' once, for this session, or always, or deny to block it.",
            toolName: nil, choices: [.once, .session, .always, .deny]
        ))
    }

    static func otherApproval() -> PendingRequest {
        let command = "MCP tool 'create_event' on UNTRUSTED server 'calendar' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n" + #"""
        {"summary": "Check in with the guesthouse: free cancellation until 20 May, 6 pm", "all_day": true, "availability": "AVAILABILITY_FREE", "end_time": "2027-05-14T00:00:00", "notification_level": "NONE", "start_time": "2027-05-13T00:00:00", "use_default_reminders": true, "description": "Free cancellation ends on 20 May at 18:00. Confirm the booking by then, or cancel it so the deposit is refunded. Ask about the parking spaces for two cars while you are on the phone.", "calendar_id": "family-0a1b2c3d4e@group.calendar.example.com"}
        """#
        return .approval(ApprovalRequest(
            id: "prompt-7c1d2e3f4a50", command: command, description: "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'create_event' once, for this session, or always, or deny to block it.",
            toolName: nil, choices: [.once, .session, .always, .deny]
        ))
    }

    static func mcpApproval() -> PendingRequest {
        let command = "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n" + #"""
        {
          "calendarId": "family@group.calendar.example.com",
          "eventId": "evt_8f2c41",
          "summary": "Anna and Jonas: ceremony",
          "start": "2026-12-19T14:00:00+01:00",
          "end": "2026-12-19T15:30:00+01:00",
          "location": "Town Hall, Main Street 1",
          "description": "Ceremony at 14:00, then coffee and cake in the garden. Please arrive 15 minutes early and bring the signed forms. Parking is limited, so carpooling is appreciated. Dress code is smart casual."
        }
        """#
        return .approval(ApprovalRequest(
            id: "prompt-5b3e1a7c9d02", command: command, description: "Server 'calendar' is configured 'trust: untrusted'. Approve to run 'update_event' once, for this session, or always, or deny to block it.",
            toolName: nil, choices: [.once, .session, .always, .deny]
        ))
    }

    static func sendApproval(_ fixture: ChatFixture) -> PendingRequest? {
        let header = "MCP tool 'send_message' on UNTRUSTED server 'gmail' wants to run. This tool is write-capable (no readOnlyHint=true annotation) and may modify external state.\n\nArguments:\n"
        let paragraph = "The ferry leaves Bodo at 07:10 on Friday and reaches Moskenes at 10:15. We stay two nights in Reine, then drive to Henningsvaer on Sunday. "
        let arguments = switch fixture {
        case .approvalSendLong:
            #"""
            {
              "to": ["maja@example.com"],
              "cc": ["anders@example.com", "ida@example.com", "nils@example.com", "olle@example.com", "sara@example.com"],
              "subject": "Lofoten itinerary",
              "body": "Hi Maja,\n\n\#(String(repeating: paragraph, count: 6))\n\nBest,\nVera"
            }
            """#
        case .approvalSendCut:
            #"""
            {
              "to": [
                "maja@example.com"
              ],
              "subject": "Lofoten itinerary",
              "body": "Hi Maja,\n\n\#(paragraph)\#(paragraph)
            """# + "\n... [arguments truncated]"
        default:
            #"""
            {
              "to": ["maja@example.com"],
              "cc": ["anders@example.com"],
              "bcc": [],
              "subject": "Lofoten itinerary",
              "body": "Hi Maja,\n\nThe ferry leaves Bodo at 07:10 on Friday. I will send the full plan tonight.\n\nBest,\nVera",
              "attachments": [{"content": "JVBERi0xLjQK", "filename": "itinerary.pdf", "mimeType": "application/pdf", "inline": false}]
            }
            """#
        }
        let command = header + arguments
        return .approval(ApprovalRequest(
            id: "srq-4a8d2c6e0b13", command: command, description: "", toolName: nil, choices: [.once, .session, .always, .deny],
            send: SendApproval(command: command, servers: ["gmail"])
        ))
    }
}
