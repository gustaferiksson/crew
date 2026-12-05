import Foundation

nonisolated struct AccountScope: Equatable, Sendable {
    struct Access: OptionSet, Sendable {
        let rawValue: Int

        static let reads = Access(rawValue: 1)
        static let writes = Access(rawValue: 2)
    }

    let url: String
    let words: String
    let access: Access

    init(_ name: String, _ words: String, for access: Access) {
        url = "https://www.googleapis.com/auth/" + name
        self.words = words
        self.access = access
    }
}

nonisolated struct AccountService: Equatable, Identifiable, Sendable {
    let name: String
    let title: String
    let summary: String
    let url: String
    let scopes: [AccountScope]
    let reads: [String]
    let writes: [String]

    var id: String { name }

    func scopes(for tools: Set<String>) -> [AccountScope] {
        let needed: AccountScope.Access = [
            tools.isDisjoint(with: reads) ? [] : .reads,
            tools.isDisjoint(with: writes) ? [] : .writes,
        ]
        return scopes.filter { !$0.access.isDisjoint(with: needed) }
    }

    func config(including tools: Set<String>) -> [String: JSONValue] {
        [
            "url": .string(url),
            "protocol": .string("stateless"),
            "auth": .string("oauth"),
            "trust": .string("untrusted"),
            "tools": .object(["include": .array((reads + writes).filter(tools.contains).map(JSONValue.string))]),
            "oauth": .object(["scope": .string(scopes(for: tools).map(\.url).joined(separator: " "))]),
        ]
    }
}

nonisolated let accountServices = [
    AccountService(
        name: "gmail", title: "Gmail", summary: "Read, draft and send email.", url: "https://gmailmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("gmail.readonly", "Read your email", for: .reads), AccountScope("gmail.compose", "Draft and send email", for: .writes)],
        reads: ["search_threads", "get_thread", "get_message", "list_labels"], writes: ["create_draft", "send_message", "reply", "forward"]
    ),
    AccountService(
        name: "google-calendar", title: "Google Calendar", summary: "See, create and change events.", url: "https://calendarmcp.googleapis.com/mcp/v1",
        scopes: [
            AccountScope("calendar.calendarlist.readonly", "See which calendars you have", for: .reads), AccountScope("calendar.events.freebusy", "See when you are free or busy", for: .reads),
            AccountScope("calendar.events.readonly", "Read your events", for: .reads), AccountScope("calendar.events", "Create, change and delete events", for: .writes),
        ],
        reads: ["list_calendars", "list_events", "get_event", "search_events", "suggest_time"], writes: ["create_event", "update_event", "respond_to_event", "delete_event"]
    ),
    AccountService(
        name: "google-drive", title: "Google Drive", summary: "Find, read and manage files.", url: "https://drivemcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("drive.readonly", "Read your files", for: .reads), AccountScope("drive.file", "Create files and change the ones it made", for: .writes)],
        reads: ["search_files", "list_recent_files", "get_file_metadata", "read_file_content", "download_file_content"], writes: ["create_file", "copy_file", "update_file", "trash_file", "share_file"]
    ),
    AccountService(
        name: "google-docs", title: "Google Docs", summary: "Read and edit documents.", url: "https://docsmcp.googleapis.com/mcp/v1",
        scopes: [
            AccountScope("drive.readonly", "Read your files", for: .reads), AccountScope("documents.readonly", "Read your documents", for: .reads),
            AccountScope("drive.file", "Create files and change the ones it made", for: .writes), AccountScope("documents", "Edit your documents", for: .writes),
        ],
        reads: ["read_doc"], writes: ["update_doc"]
    ),
    AccountService(
        name: "google-sheets", title: "Google Sheets", summary: "Read and edit spreadsheets.", url: "https://sheetsmcp.googleapis.com/mcp/v1",
        scopes: [
            AccountScope("drive.readonly", "Read your files", for: .reads), AccountScope("spreadsheets.readonly", "Read your spreadsheets", for: .reads),
            AccountScope("drive.file", "Create files and change the ones it made", for: .writes), AccountScope("spreadsheets", "Edit your spreadsheets", for: .writes),
        ],
        reads: ["get_spreadsheet", "get_values"], writes: ["append_values", "update_values", "update_formulas", "update_spreadsheet"]
    ),
    AccountService(
        name: "google-tasks", title: "Google Tasks", summary: "See and manage your tasks.", url: "https://tasksmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("tasks.readonly", "Read your tasks", for: .reads), AccountScope("tasks", "Create and change your tasks", for: .writes)],
        reads: ["list_task_lists", "list_tasks", "get_task"], writes: ["create_task", "update_task", "complete_task", "delete_task"]
    ),
]
