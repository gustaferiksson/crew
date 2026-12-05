import Foundation

extension ChatFixture {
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
