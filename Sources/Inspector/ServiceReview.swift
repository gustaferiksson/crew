import SwiftUI

struct ServiceReview: View {
    let bot: Bot
    let service: AccountService
    let store: BotConnections
    let done: () -> Void

    @Environment(Connection.self) private var connection
    @State private var tools: Set<String>
    @State private var failure: String?
    @State private var isSaving = false

    init(bot: Bot, service: AccountService, store: BotConnections, done: @escaping () -> Void) {
        self.bot = bot
        self.service = service
        self.store = store
        self.done = done
        _tools = State(initialValue: Set(service.reads))
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ConnectionIcon(name: service.name)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(service.title)
                            .font(.headline)
                        Text(service.url)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                }
            }
            Section {
                ForEach(service.reads + service.writes, id: \.self, content: toolRow)
            } header: {
                Text("What \(bot.title) can do")
            } footer: {
                Text("Tools you switch on that may change things ask for your approval in the chat first.")
            }
            let scopes = service.scopes(for: tools)
            Section {
                ForEach(scopes, id: \.url) { Text($0.words) }
                DisclosureGroup("Scope Addresses") {
                    ForEach(scopes, id: \.url) { scope in
                        Text(scope.url)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                    }
                }
            } header: {
                Text("Access Google will be asked for")
            } footer: {
                Text("If you use Google Workspace, an admin sets Admin console > Agent access management > User review for external agents to Allow, so Google does not ask on top of Hermes.")
            }
            Section {
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if let failure {
                        Text(failure)
                            .foregroundStyle(.red)
                    }
                    Text("Only \(bot.title) gets this. Other bots are unchanged. It shows Needs Sign-In until you sign in.")
                }
            }
        }
        .formStyle(.grouped)
        .disabled(isSaving)
        .navigationTitle(service.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    Button("Add", systemImage: "checkmark", role: .confirm, action: add)
                        .disabled(tools.isEmpty || connection.state != .connected)
                }
            }
        }
    }

    private func toolRow(_ tool: String) -> some View {
        Toggle(isOn: Binding(get: { tools.contains(tool) }, set: { if $0 { tools.insert(tool) } else { tools.remove(tool) } })) {
            Text(tool)
                .lineLimit(1)
                .truncationMode(.middle)
            if tools.contains(tool), service.writes.contains(tool) {
                Text("Asks you every time")
            }
        }
    }

    private func add() {
        guard let server = connection.session?.server, let gateway = connection.gateway, !isSaving else { return }
        isSaving = true
        failure = nil
        Task {
            defer { isSaving = false }
            do {
                try await store.add(service, tools: tools, gateway: gateway, on: server, with: connection.urlSession)
                done()
            } catch {
                failure = error.localizedDescription
            }
        }
    }
}
