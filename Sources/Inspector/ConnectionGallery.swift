import Foundation

nonisolated enum ConnectionCategory: String, CaseIterable, Sendable {
    case productivity = "Productivity"
    case developer = "Developer Tools"
    case data = "Data & Monitoring"
    case business = "Business & Finance"
    case design = "Design & Media"
    case reference = "Reference"
    case travel = "Travel & Lifestyle"
    case other = "Other"
}

nonisolated struct ConnectionLook: Equatable, Sendable {
    let title: String
    let category: ConnectionCategory
    let symbol: String
    var tokenPage: URL? = nil
}

nonisolated let connectionLooks: [String: ConnectionLook] = [
    "airtable": ConnectionLook(title: "Airtable", category: .productivity, symbol: "tablecells"),
    "algolia": ConnectionLook(title: "Algolia", category: .developer, symbol: "magnifyingglass"),
    "alltrails": ConnectionLook(title: "AllTrails", category: .travel, symbol: "figure.hiking"),
    "amplitude": ConnectionLook(title: "Amplitude", category: .data, symbol: "chart.bar"),
    "asana": ConnectionLook(title: "Asana", category: .productivity, symbol: "checklist"),
    "atlassian": ConnectionLook(title: "Atlassian", category: .productivity, symbol: "rectangle.stack"),
    "attio": ConnectionLook(title: "Attio", category: .business, symbol: "person.crop.rectangle.stack"),
    "aws-knowledge": ConnectionLook(title: "AWS Knowledge", category: .reference, symbol: "books.vertical"),
    "betterstack": ConnectionLook(title: "Better Stack", category: .data, symbol: "waveform.path.ecg"),
    "buildkite": ConnectionLook(title: "Buildkite", category: .developer, symbol: "hammer"),
    "calendly": ConnectionLook(title: "Calendly", category: .productivity, symbol: "calendar.badge.clock"),
    "canva": ConnectionLook(title: "Canva", category: .design, symbol: "paintpalette"),
    "circleci": ConnectionLook(title: "CircleCI", category: .developer, symbol: "arrow.triangle.2.circlepath"),
    "clickup": ConnectionLook(title: "ClickUp", category: .productivity, symbol: "checkmark.circle"),
    "close": ConnectionLook(title: "Close", category: .business, symbol: "phone"),
    "cloudflare": ConnectionLook(title: "Cloudflare", category: .developer, symbol: "cloud"),
    "cloudinary": ConnectionLook(title: "Cloudinary", category: .design, symbol: "photo.on.rectangle"),
    "comfy-cloud": ConnectionLook(title: "Comfy Cloud", category: .design, symbol: "wand.and.stars"),
    "context7": ConnectionLook(title: "Context7", category: .reference, symbol: "book"),
    "craft": ConnectionLook(title: "Craft", category: .productivity, symbol: "doc.richtext"),
    "datadog": ConnectionLook(title: "Datadog", category: .data, symbol: "chart.xyaxis.line"),
    "deepwiki": ConnectionLook(title: "DeepWiki", category: .reference, symbol: "book.closed"),
    "dropbox": ConnectionLook(title: "Dropbox", category: .productivity, symbol: "folder"),
    "figma": ConnectionLook(title: "Figma", category: .design, symbol: "pencil.and.ruler"),
    "fireflies": ConnectionLook(title: "Fireflies", category: .productivity, symbol: "waveform"),
    "gamma": ConnectionLook(title: "Gamma", category: .design, symbol: "play.rectangle"),
    "github": ConnectionLook(title: "GitHub", category: .developer, symbol: "chevron.left.forwardslash.chevron.right", tokenPage: URL(string: "https://github.com/settings/personal-access-tokens/new")),
    "gitlab": ConnectionLook(title: "GitLab", category: .developer, symbol: "arrow.triangle.branch"),
    "globalping": ConnectionLook(title: "Globalping", category: .developer, symbol: "network"),
    "grafana": ConnectionLook(title: "Grafana", category: .data, symbol: "gauge.with.dots.needle.33percent"),
    "gmail": ConnectionLook(title: "Gmail", category: .productivity, symbol: "envelope"),
    "google-calendar": ConnectionLook(title: "Google Calendar", category: .productivity, symbol: "calendar"),
    "google-docs": ConnectionLook(title: "Google Docs", category: .productivity, symbol: "doc.text"),
    "google-drive": ConnectionLook(title: "Google Drive", category: .productivity, symbol: "externaldrive"),
    "google-sheets": ConnectionLook(title: "Google Sheets", category: .productivity, symbol: "tablecells"),
    "google-tasks": ConnectionLook(title: "Google Tasks", category: .productivity, symbol: "checklist"),
    "granola": ConnectionLook(title: "Granola", category: .productivity, symbol: "note.text"),
    "hugging_face": ConnectionLook(title: "Hugging Face", category: .developer, symbol: "face.smiling"),
    "indeed": ConnectionLook(title: "Indeed", category: .business, symbol: "briefcase"),
    "intercom": ConnectionLook(title: "Intercom", category: .business, symbol: "bubble.left.and.bubble.right"),
    "kiwi": ConnectionLook(title: "Kiwi.com", category: .travel, symbol: "airplane"),
    "klaviyo": ConnectionLook(title: "Klaviyo", category: .business, symbol: "envelope"),
    "linear": ConnectionLook(title: "Linear", category: .productivity, symbol: "list.bullet.rectangle"),
    "microsoft-learn": ConnectionLook(title: "Microsoft Learn", category: .reference, symbol: "graduationcap"),
    "miro": ConnectionLook(title: "Miro", category: .productivity, symbol: "scribble.variable"),
    "mixpanel": ConnectionLook(title: "Mixpanel", category: .data, symbol: "chart.pie"),
    "monday": ConnectionLook(title: "monday.com", category: .productivity, symbol: "rectangle.split.3x1"),
    "motherduck": ConnectionLook(title: "MotherDuck", category: .data, symbol: "bird"),
    "n8n-official": ConnectionLook(title: "n8n", category: .productivity, symbol: "point.3.filled.connected.trianglepath.dotted"),
    "neon": ConnectionLook(title: "Neon", category: .developer, symbol: "cylinder.split.1x2"),
    "netlify": ConnectionLook(title: "Netlify", category: .developer, symbol: "globe"),
    "notion": ConnectionLook(title: "Notion", category: .productivity, symbol: "doc.text"),
    "paypal": ConnectionLook(title: "PayPal", category: .business, symbol: "dollarsign.circle"),
    "plaid": ConnectionLook(title: "Plaid", category: .business, symbol: "building.columns"),
    "postman": ConnectionLook(title: "Postman", category: .developer, symbol: "paperplane"),
    "prisma-postgres": ConnectionLook(title: "Prisma Postgres", category: .developer, symbol: "cylinder"),
    "railway": ConnectionLook(title: "Railway", category: .developer, symbol: "tram"),
    "rentahuman": ConnectionLook(title: "RentAHuman", category: .business, symbol: "person.2"),
    "robinhood": ConnectionLook(title: "Robinhood", category: .business, symbol: "banknote"),
    "semgrep": ConnectionLook(title: "Semgrep", category: .developer, symbol: "lock.shield"),
    "sentry": ConnectionLook(title: "Sentry", category: .developer, symbol: "ant"),
    "square": ConnectionLook(title: "Square", category: .business, symbol: "cart"),
    "strava": ConnectionLook(title: "Strava", category: .travel, symbol: "figure.run"),
    "stripe": ConnectionLook(title: "Stripe", category: .business, symbol: "creditcard"),
    "supabase": ConnectionLook(title: "Supabase", category: .developer, symbol: "server.rack"),
    "todoist": ConnectionLook(title: "Todoist", category: .productivity, symbol: "checkmark.square"),
    "trivago": ConnectionLook(title: "trivago", category: .travel, symbol: "bed.double"),
    "twelve-data": ConnectionLook(title: "Twelve Data", category: .data, symbol: "chart.line.uptrend.xyaxis"),
    "twilio-docs": ConnectionLook(title: "Twilio Docs", category: .reference, symbol: "doc.text.magnifyingglass"),
    "unreal-engine": ConnectionLook(title: "Unreal Engine", category: .developer, symbol: "gamecontroller"),
    "vercel": ConnectionLook(title: "Vercel", category: .developer, symbol: "triangle"),
    "webflow": ConnectionLook(title: "Webflow", category: .design, symbol: "rectangle.3.group"),
    "wolfram": ConnectionLook(title: "Wolfram", category: .reference, symbol: "function"),
    "wordpress-com": ConnectionLook(title: "WordPress.com", category: .design, symbol: "newspaper"),
    "zapier": ConnectionLook(title: "Zapier", category: .productivity, symbol: "bolt"),
]

nonisolated struct AccountScope: Equatable, Sendable {
    let url: String
    let words: String

    init(_ name: String, _ words: String) {
        url = "https://www.googleapis.com/auth/" + name
        self.words = words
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
    var host: String { URL(string: url)?.host() ?? url }

    func config(including tools: Set<String>) -> [String: JSONValue] {
        [
            "url": .string(url),
            "protocol": .string("stateless"),
            "auth": .string("oauth"),
            "trust": .string("untrusted"),
            "tools": .object(["include": .array((reads + writes).filter(tools.contains).map(JSONValue.string))]),
            "oauth": .object(["scope": .string(scopes.map(\.url).joined(separator: " "))]),
        ]
    }
}

nonisolated let accountServices = [
    AccountService(
        name: "gmail", title: "Gmail", summary: "Read, draft and send email.", url: "https://gmailmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("gmail.readonly", "Read your email"), AccountScope("gmail.compose", "Draft and send email"), AccountScope("gmail.modify", "Label and trash your email")],
        reads: ["search_threads", "get_thread", "get_message", "list_labels"], writes: ["create_draft", "send_message", "reply", "forward"]
    ),
    AccountService(
        name: "google-calendar", title: "Google Calendar", summary: "See, create and change events.", url: "https://calendarmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("calendar.calendarlist.readonly", "See which calendars you have"), AccountScope("calendar.events.freebusy", "See when you are free or busy"), AccountScope("calendar.events.readonly", "Read your events"), AccountScope("calendar.events", "Create, change and delete events")],
        reads: ["list_calendars", "list_events", "get_event", "search_events", "suggest_time"], writes: ["create_event", "update_event", "respond_to_event", "delete_event"]
    ),
    AccountService(
        name: "google-drive", title: "Google Drive", summary: "Find, read and manage files.", url: "https://drivemcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("drive.readonly", "Read your files"), AccountScope("drive.file", "Create files and change the ones it made")],
        reads: ["search_files", "list_recent_files", "get_file_metadata", "read_file_content", "download_file_content"], writes: ["create_file", "copy_file", "update_file", "trash_file", "share_file"]
    ),
    AccountService(
        name: "google-docs", title: "Google Docs", summary: "Read and edit documents.", url: "https://docsmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("drive.readonly", "Read your files"), AccountScope("drive.file", "Create files and change the ones it made"), AccountScope("documents.readonly", "Read your documents"), AccountScope("documents", "Edit your documents")],
        reads: ["read_doc"], writes: ["update_doc"]
    ),
    AccountService(
        name: "google-sheets", title: "Google Sheets", summary: "Read and edit spreadsheets.", url: "https://sheetsmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("drive.readonly", "Read your files"), AccountScope("drive.file", "Create files and change the ones it made"), AccountScope("spreadsheets.readonly", "Read your spreadsheets"), AccountScope("spreadsheets", "Edit your spreadsheets")],
        reads: ["get_spreadsheet", "get_values"], writes: ["append_values", "update_values", "update_formulas", "update_spreadsheet"]
    ),
    AccountService(
        name: "google-tasks", title: "Google Tasks", summary: "See and manage your tasks.", url: "https://tasksmcp.googleapis.com/mcp/v1",
        scopes: [AccountScope("tasks.readonly", "Read your tasks"), AccountScope("tasks", "Create and change your tasks")],
        reads: ["list_task_lists", "list_tasks", "get_task"], writes: ["create_task", "update_task", "complete_task", "delete_task"]
    ),
]

nonisolated let connectionExtras = [
    MCPCatalogEntry(name: "github", description: "Repositories, issues, and pull requests on GitHub.", transport: "http", authType: "header", requiredEnv: [], command: nil, args: [], url: "https://api.githubcopilot.com/mcp/", postInstall: "", installed: false),
    MCPCatalogEntry(name: "granola", description: "Meeting notes and transcripts from Granola.", transport: "http", authType: "oauth", requiredEnv: [], command: nil, args: [], url: "https://mcp.granola.ai/mcp", postInstall: "", installed: false),
    MCPCatalogEntry(name: "zapier", description: "Actions in thousands of apps through your Zapier account.", transport: "http", authType: "oauth", requiredEnv: [], command: nil, args: [], url: "https://mcp.zapier.com/api/v1/connect", postInstall: "", installed: false),
]

nonisolated func gallerySections(catalog: [MCPCatalogEntry], servers: [MCPServer], query: String) -> [(category: ConnectionCategory, entries: [MCPCatalogEntry])] {
    let extras = connectionExtras.filter { extra in !catalog.contains { $0.name == extra.name } }.map { extra in
        var extra = extra
        extra.installed = servers.contains { $0.name == extra.name }
        return extra
    }
    let title = { (entry: MCPCatalogEntry) in connectionLooks[entry.name]?.title ?? entry.name }
    let matches = (catalog + extras).filter { entry in
        query.isEmpty || [title(entry), entry.name, entry.description, (connectionLooks[entry.name]?.category ?? .other).rawValue].contains { $0.localizedStandardContains(query) }
    }
    let grouped = Dictionary(grouping: matches) { connectionLooks[$0.name]?.category ?? .other }

    return ConnectionCategory.allCases.compactMap { category in
        grouped[category].map { (category, $0.sorted { title($0).localizedStandardCompare(title($1)) == .orderedAscending }) }
    }
}
