import SwiftUI

private let ada = Bot(
    name: "ada", displayName: nil, description: "Research assistant. Digs through papers, docs and the web, then writes up what it finds.",
    model: "claude-opus-4-5", isDefault: false, hasAvatar: false,
    canonicalSession: CanonicalSession(
        id: StoredSessionID(rawValue: "s-ada"), resolvedID: StoredSessionID(rawValue: "s-ada"), preview: "Running the migration dry run now.",
        lastActive: .now.addingTimeInterval(-12 * 60), messageCount: 148
    ),
    meta: BotMeta(title: "Ada", role: "Research Lead", shape: "blob", color: "#8b5cf6", expression: "happy"), metaRevision: 1
)

private let adaTodos = [
    TodoItem(id: "1", content: "Read the migration guide", status: .completed),
    TodoItem(id: "2", content: "Snapshot the staging database", status: .completed),
    TodoItem(id: "3", content: "Run the migration dry run", status: .inProgress),
    TodoItem(id: "4", content: "Compare row counts before and after", status: .pending),
    TodoItem(id: "5", content: "Write up the rollback plan", status: .pending),
    TodoItem(id: "6", content: "Ping the on-call channel", status: .cancelled),
]

struct InspectorFixtureScreen: View {
    let tab: InspectorTab
    var snapshot: Snapshot?

    private let routines = [
        RoutineJob(
            id: "a4", name: "[bot:ada] Literature scan", title: "Literature scan", prompt: "Scan new preprints.",
            schedule: "0 6 * * *", nextRun: .now.addingTimeInterval(20 * 3600), lastRun: .now.addingTimeInterval(-24 * 3600),
            lastStatus: "ok", issue: nil, isPaused: false, destination: .room(Snapshot.fixtureRoom.id), liveRunID: "e4", tracksRuns: true
        ),
        RoutineJob(
            id: "a7", name: "[bot:ada] Dataset refresh", title: "Dataset refresh", prompt: "Refresh the datasets.",
            schedule: "every 360m", nextRun: .now.addingTimeInterval(5 * 3600), lastRun: .now.addingTimeInterval(-6 * 3600),
            lastStatus: "ok", issue: nil, isPaused: false, liveRunID: "e7", tracksRuns: true
        ),
        RoutineJob(
            id: "a5", name: "[bot:ada] Citation check", title: "Citation check", prompt: "Check the draft's citations.",
            schedule: "every 1440m", nextRun: .now.addingTimeInterval(23 * 3600), lastRun: .now.addingTimeInterval(-50 * 60),
            lastStatus: "cancelled", issue: nil, isPaused: false, destination: .room("room-disbanded")
        ),
        RoutineJob(
            id: "a6", name: "[bot:ada] Lab notes", title: "Lab notes", prompt: "Tidy the lab notes.",
            schedule: "0 * * * *", nextRun: .now.addingTimeInterval(25 * 60), lastRun: .now.addingTimeInterval(-3 * 3600),
            lastStatus: "missed", issue: nil, isPaused: false, missedRuns: 3
        ),
        RoutineJob(
            id: "a1", name: "[bot:ada] Morning briefing", title: "Morning briefing", prompt: "Summarise overnight papers.",
            schedule: "0 8 * * 1-5", nextRun: .now.addingTimeInterval(16 * 3600), lastRun: .now.addingTimeInterval(-8 * 3600),
            lastStatus: "ok", issue: nil, isPaused: false
        ),
        RoutineJob(
            id: "a2", name: "[bot:ada] Inbox sweep", title: "Inbox sweep", prompt: "Triage the inbox.",
            schedule: "every 120m", nextRun: .now.addingTimeInterval(40 * 60), lastRun: .now.addingTimeInterval(-80 * 60),
            lastStatus: "error", issue: "Model provider returned 429 Too Many Requests.", isPaused: false
        ),
        RoutineJob(
            id: "a3", name: "[bot:ada] Weekly digest", title: "Weekly digest", prompt: "Write the weekly digest.",
            schedule: "30 17 * * 5", nextRun: nil, lastRun: .now.addingTimeInterval(-6 * 24 * 3600),
            lastStatus: "ok", issue: nil, isPaused: true
        ),
    ]

    var body: some View {
        #if os(macOS)
        NavigationStack {
            ContentUnavailableView("Chat", systemImage: "bubble.left.and.bubble.right")
                .inspector(isPresented: .constant(true)) {
                    NavigationStack { inspector }
                        .inspectorColumnWidth(min: inspectorWidth.min, ideal: snapshot == .inspectorPasswordsNarrow ? inspectorWidth.min : inspectorWidth.ideal, max: inspectorWidth.max)
                }
        }
        .modifier(PasswordsFixtureSheets(snapshot: snapshot, vault: vault))
        .modifier(ConnectionsFixtureSheets(snapshot: snapshot, store: connections))
        #else
        NavigationStack(path: .constant([0])) {
            Text("Ada")
                .navigationDestination(for: Int.self) { _ in inspector }
        }
        .dynamicTypeSize(snapshot == .inspectorPasswordsNarrow ? .accessibility1 : .large)
        .modifier(PasswordsFixtureSheets(snapshot: snapshot, vault: vault))
        .modifier(ConnectionsFixtureSheets(snapshot: snapshot, store: connections))
        #endif
    }

    @State private var vault = InspectorFixtureScreen.vault(for: Snapshot.requested)
    @State private var connections = InspectorFixtureScreen.connections

    static let hosted: HostedStore = {
        let app = { (slug: String, name: String, description: String, category: String) in
            HostedApp(slug: slug, name: name, description: description, category: category, logoURL: URL(string: "https://logos.composio.dev/api/\(slug)"))
        }
        let row = { (slug: String, status: String?) in
            HostedRow(connector: slug, connected: status == "active", connectionStatus: status, statusReason: status == "expired" ? "The sign-in expired." : nil)
        }
        return HostedStore(
            fixture: [
                app("gmail", "Gmail", "Read, search and send email", "Communication"),
                app("googlecalendar", "Google Calendar", "Read and manage events", "Work management"),
                app("notion", "Notion", "Read and edit pages and databases", "Files and docs"),
                app("slack", "Slack", "Read and post messages in channels", "Communication"),
                app("linear", "Linear", "Read and manage issues and projects", "Work management"),
                app("airtable", "Airtable", "Read and edit bases, tables, and records", "Files and docs"),
                app("amplitude_mcp", "Amplitude", "Use Amplitude through Hermes", "Developer"),
                app("shopify", "Shopify", "Read orders, products and customers", "Commerce"),
            ],
            rows: [row("gmail", nil), row("googlecalendar", "expired"), row("notion", "active"), row("slack", nil), row("linear", nil), row("airtable", nil), row("amplitude_mcp", nil), row("shopify", nil)],
            attempts: ["googlecalendar": .waiting]
        )
    }()

    private static var connections: BotConnections {
        let server = { (name: String, url: String, auth: String?, enabled: Bool) in
            MCPServer(name: name, transport: "http", url: url, command: nil, args: [], auth: auth, enabled: enabled, source: "config", plugin: nil)
        }
        let deepwikiTools = [
            MCPTool(name: "ask_wiki_question", description: "Ask any question about a GitHub repository's codebase and get an AI-powered a...", schemaChars: 539),
            MCPTool(name: "read_wiki_contents", description: "View documentation about a GitHub repository.", schemaChars: 316),
            MCPTool(name: "read_wiki_structure", description: "Get a list of documentation topics for a GitHub repository.", schemaChars: 331),
        ]
        let fileTools = ["read", "write", "edit", "move", "copy", "delete", "list", "search", "stat", "watch", "zip", "unzip"].flatMap { verb in
            [MCPTool(name: "\(verb)_file", description: "\(verb.capitalized) one file in the shared folder.", schemaChars: 240), MCPTool(name: "\(verb)_folder", description: "\(verb.capitalized) a folder and everything in it, following the folder's sharing rules.", schemaChars: 310)]
        }
        var deepwiki = server("deepwiki", "https://mcp.deepwiki.com/mcp", nil, true)
        deepwiki.tools = .object(["exclude": .array([.string("read_wiki_s*")])])
        return BotConnections(
            fixture: "ada",
            servers: [
                deepwiki,
                server("files", "http://host.containers.internal:8766/mcp", "header", true),
                server("linear", "https://mcp.linear.app/mcp", "oauth", true),
                server("notion", "https://mcp.notion.com/mcp", "oauth", true),
                server("research-archive-with-a-very-long-server-name", "https://archive.example.com/mcp", nil, true),
                server("wolfram", "https://mcp.wolframalpha.com/mcp", nil, false),
            ],
            tests: [
                "deepwiki": MCPTestResult(ok: true, error: nil, tools: deepwikiTools),
                "files": MCPTestResult(ok: true, error: nil, tools: fileTools),
                "linear": MCPTestResult(ok: false, error: "MCP OAuth for 'linear': no cached tokens found.", tools: []),
                "research-archive-with-a-very-long-server-name": MCPTestResult(ok: false, error: "[SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed: self-signed certificate (_ssl.c:1082)", tools: []),
            ],
            signingIn: ["notion": "flow"]
        )
    }

    private static func vault(for snapshot: Snapshot?) -> BotVault {
        let local = { (id: String, host: String, user: String?, created: String, otp: Bool) in
            VaultItem(id: id, kind: "login", label: host, origin: "https://\(host)", createdAt: created, identifier: user, identifierType: user.map { $0.contains("@") ? "email" : "username" }, hasOtp: otp ? true : nil, backend: "local")
        }
        let installed = [VaultSource(name: "local", installed: true, enabled: true, unlocked: true), VaultSource(name: "onepassword", installed: true, enabled: true, unlocked: true)]
        if snapshot == .inspectorPasswordsEmpty {
            return BotVault(fixture: "ada", items: [], sources: [VaultSource(name: "local", installed: true, enabled: true, unlocked: true), VaultSource(name: "onepassword", installed: false, enabled: false, unlocked: false)], tokenSaved: false, terminalBackend: "docker")
        }
        if snapshot == .inspectorPasswordsError {
            return BotVault(fixture: "ada", items: nil, listFailed: true, sources: installed, tokenSaved: true)
        }
        return BotVault(fixture: "ada", items: [
            local("vault_a1", "github.com", "ada@example.com", "2026-09-02T10:00:00+00:00", false),
            local("vault_a2", "accounts.google.com", "ada.lovelace@gmail.com", "2026-09-12T10:00:00+00:00", true),
            local("vault_a3", "www.sj.se", "ada", "2026-08-01T10:00:00+00:00", false),
            local("vault_a4", "www.sj.se", "ada", "2026-10-14T10:00:00+00:00", false),
            local("vault_a5", "booking.long-subdomain-for-reservations.example-travel-platform.com", "ada.lovelace.research.lead@analytical-engines.example.com", "2026-10-01T10:00:00+00:00", false),
            VaultItem(id: "vault_p1", kind: "payment", label: "Shopping card •••• 4242 · www.zalando.se", origin: "https://www.zalando.se", createdAt: "2026-10-01T10:00:00+00:00", backend: "local"),
            VaultItem(id: "op:figma", kind: "login", label: "Figma", origin: "https://www.figma.com", createdAt: "", identifier: "ada@example.com", identifierType: "username", allowedOrigins: ["https://www.figma.com", "https://figma.com"], backend: "onepassword"),
            VaultItem(id: "op:slack", kind: "login", label: "Slack app", origin: "androidapp://com.slack", createdAt: "", backend: "onepassword"),
        ], sources: installed, tokenSaved: true)
    }

    private var shops: ShopList? {
        guard snapshot?.isPasswords == true else { return nil }
        if snapshot == .inspectorPasswordsEmpty { return ShopList(card: MasterCard(label: nil, last4: nil, problem: "missing"), shops: [], terminalBackend: "docker", gate: true) }
        let shop = Shop(id: "v1", origin: "https://www.zalando.se", host: "www.zalando.se", createdAt: Date.now.timeIntervalSince1970 - 9 * 86400, lastPaidAt: nil, stale: false, punycode: false)
        return ShopList(card: MasterCard(label: "Shopping card", last4: "4242", problem: nil), shops: [shop], terminalBackend: "local", gate: true)
    }

    private let conversations = [
        Conversation(id: StoredSessionID(rawValue: "c1"), title: "Find shared knowledge base endpoint", source: "api_server", startedAt: Date.now.addingTimeInterval(-40 * 60).timeIntervalSince1970, lastActive: Date.now.addingTimeInterval(-35 * 60).timeIntervalSince1970),
        Conversation(id: StoredSessionID(rawValue: "c2"), title: "Compare three weekend flights", source: "tui", startedAt: Date.now.addingTimeInterval(-5 * 3600).timeIntervalSince1970, lastActive: nil),
        Conversation(id: StoredSessionID(rawValue: "c3"), title: "Morning briefing · Oct 13 08:00", source: "cron", startedAt: Date.now.addingTimeInterval(-30 * 3600).timeIntervalSince1970, lastActive: nil),
    ]

    @ViewBuilder
    private var inspector: some View {
        if [.inspectorConnections, .addConnection, .addConnectionApp, .customConnection, .githubConnection].contains(snapshot) {
            Form { ConnectionsSection(bot: ada, store: connections, isAdding: .constant(false), opened: .constant(nil)) }
                .formStyle(.grouped)
        } else if snapshot == .inspectorVoice {
            Form { BotVoicePicker(bot: ada) }
                .formStyle(.grouped)
        } else if snapshot == .inspectorRooms {
            Form { BotRooms(bot: ada, isPresented: .constant(true)) { _ in } }
                .formStyle(.grouped)
        } else {
            botInspector
        }
    }

    private var botInspector: some View {
        BotInspector(
            bot: ada, tab: tab, routines: RoutineStore(fixture: snapshot == .inspectorRoutinesEmpty ? [] : routines, stopping: ["a7"]), draft: Snapshot.profileDraft, conversations: conversations, shops: shops, vault: vault, connections: connections,
            openedConnection: connections.servers?.first { $0.name == snapshot.flatMap { [.connectionPage: "deepwiki", .connectionPageMany: "files", .connectionPageSignIn: "linear"][$0] } },
            models: Snapshot.profileModels,
            isPresented: .constant(true)
        )
            .environment(ChatSessions(fixture: [ada.id: ChatSession(fixture: ada, transcript: Transcript(), todos: adaTodos, runtime: [.connectionPage, .connectionPageMany].contains(snapshot) ? RuntimeSessionID(rawValue: "live") : nil)]))
            .sheet(isPresented: .constant(snapshot == .editRoutine)) {
                RoutineEditor(bot: ada, store: RoutineStore(fixture: routines), job: routines.first)
            }
            .overlay(alignment: .topLeading) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("request-log")
                    .accessibilityLabel("Request log")
                    .accessibilityValue(vault.requests.isEmpty ? "none" : vault.requests.joined(separator: ","))
            }
    }
}

private struct PasswordsFixtureSheets: ViewModifier {
    let snapshot: Snapshot?
    let vault: BotVault

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: .constant([.addLogin, .addLoginInvalid, .editLogin].contains(snapshot))) {
                LoginSheet(
                    bot: ada, vault: vault, editing: snapshot == .editLogin ? vault.items?.first : nil,
                    fixture: snapshot == .addLoginInvalid ? LoginEntry(website: "not a website", username: "", password: "") : nil,
                    failure: snapshot == .editLogin ? String(localized: "Couldn't save the login on the server.") : nil
                ) { _ in }
            }
            .sheet(isPresented: .constant(snapshot == .connectOnePassword)) {
                ConnectOnePasswordSheet(bot: ada, vault: BotVault(fixture: "ada", items: [], sources: [VaultSource(name: "onepassword", installed: false, enabled: false, unlocked: false)], tokenSaved: false))
            }
    }
}

private struct ConnectionsFixtureSheets: ViewModifier {
    let snapshot: Snapshot?
    let store: BotConnections

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: .constant(snapshot == .addConnection)) {
                AddConnectionSheet(bot: ada, store: store, hosted: InspectorFixtureScreen.hosted)
            }
            .sheet(isPresented: .constant(snapshot == .addConnectionApp)) {
                NavigationStack {
                    HostedAppPage(app: InspectorFixtureScreen.hosted.apps[1], bot: ada, store: InspectorFixtureScreen.hosted) {}
                }
                #if os(macOS)
                .frame(width: 420, height: 560)
                #endif
            }
            .sheet(isPresented: .constant(snapshot == .githubConnection)) {
                NavigationStack {
                    CatalogEntryForm(entry: connectionExtras[0], store: store) {}
                }
                #if os(macOS)
                .frame(width: 420, height: 560)
                #endif
            }
            .sheet(isPresented: .constant(snapshot == .customConnection)) {
                NavigationStack {
                    CustomConnectionForm(store: store, entry: CustomConnection(name: "Docs", kind: .url, url: "https://docs.example.com/mcp", auth: .apiKey, token: "secret")) {}
                }
                #if os(macOS)
                .frame(width: 420, height: 560)
                #endif
            }
            .sheet(isPresented: .constant([.connectionAddTo, .connectionAddToResult].contains(snapshot))) {
                NavigationStack {
                    ConnectionPage(bot: ada, name: snapshot == .connectionAddTo ? "deepwiki" : "files", store: store)
                        .navigationDestination(isPresented: .constant(true)) {
                            if let deepwiki = store.servers?.first(where: { $0.name == "deepwiki" }), let files = store.servers?.first(where: { $0.name == "files" }) {
                                if snapshot == .connectionAddTo {
                                    AddToBotsPage(bot: ada, server: deepwiki, picked: ["scout", "forge"])
                                } else {
                                    AddToBotsPage(bot: ada, server: files, picked: ["default", "scout", "forge", "ledger", "atlas", "chef", "quill", "pixel"], outcomes: [
                                        "default": .added, "scout": .missingKey, "forge": .alreadyAdded, "ledger": .differentConnection, "atlas": .failed("The request timed out."),
                                        "chef": .needsSignIn, "quill": .addedOff, "pixel": .writtenKey,
                                    ])
                                }
                            }
                        }
                }
                #if os(macOS)
                .frame(width: 420, height: 560)
                #endif
            }
    }
}

struct BotPageFixtureScreen: View {
    @State private var showsBot = Snapshot.requested == .botPage
    @State private var models = Snapshot.profileModels
    @State private var chats = ChatSessions(fixture: [ada.id: ChatSession(fixture: ada, transcript: ChatFixture.history.transcript, todos: adaTodos, context: ContextUsage(used: 277_700, window: 1_000_000))])

    var body: some View {
        #if os(iOS)
        NavigationStack(path: .constant([0])) {
            Text("Crew")
                .navigationTitle("Crew")
                .navigationDestination(for: Int.self) { _ in chat }
        }
        .environment(chats)
        #else
        NavigationStack { chat }
            .inspector(isPresented: $showsBot) {
                BotInspector(bot: ada, models: models, isPresented: $showsBot)
                    .inspectorColumnWidth(min: inspectorWidth.min, ideal: inspectorWidth.ideal, max: inspectorWidth.max)
            }
            .environment(chats)
        #endif
    }

    private var chat: some View {
        ChatScreen(bot: ada, models: models, showsBot: $showsBot) { _ in }
    }
}
