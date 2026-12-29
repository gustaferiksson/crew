import SwiftUI

struct ServersForm: View {
    @Environment(Servers.self) private var servers
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    @AppStorage("username") private var firstUsername = ""
    @State private var isAdding = false
    @State private var signingIn: Server?
    @State private var settingModels: Server?
    @State private var leaving: Server?
    @State private var busy: Server.ID?
    private let signOut = SignOut()

    var body: some View {
        Form {
            ForEach(servers.all) { server in
                Section {
                    if servers.hasSeveral {
                        ServerNameField(connection: server.connection)
                    }
                    LabeledContent(servers.hasSeveral ? "Address" : "Server") {
                        Text(server.connection.identity?.server.host() ?? "").truncationMode(.middle)
                    }
                    LabeledContent("User") {
                        Text(server.connection.identity?.username ?? firstUsername).truncationMode(.middle)
                    }
                    LabeledContent("Status") {
                        HStack(spacing: 8) {
                            ServerStatusLabel(state: server.connection.state)
                            if server.connection.state == .unreachable {
                                Button("Retry", action: server.connection.retry)
                            } else if server.connection.state == .signedOut {
                                Button("Sign In…") { signingIn = server }
                            }
                        }
                    }
                } header: {
                    if servers.hasSeveral { Text(server.name) }
                }
                Section { actions(for: server) }
            }
            Section {
                Button("Add Server…") { isAdding = true }
                    .disabled(busy != nil)
                    #if os(macOS)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    #endif
            }
        }
        .formStyle(.grouped)
        .lineLimit(1)
        .sheet(isPresented: $isAdding) { ServerLoginSheet(server: nil) }
        .sheet(item: $signingIn) { ServerLoginSheet(server: $0) }
        .sheet(item: $settingModels) { ModelForAllBotsSheet().server($0) }
        .confirmationDialog(leavingTitle, isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }), titleVisibility: .visible, presenting: leaving) { server in
            Button(server.connection.state == .signedOut ? "Remove" : "Sign Out", role: .destructive) { Task { await leave(server) } }
        } message: { _ in
            if servers.hasSeveral {
                Text("Crew forgets this session and the unsent drafts, pinned cards and card choices of its bots on this device. Your other servers stay signed in.")
            } else {
                #if os(macOS)
                Text("Crew forgets this session, the unsent drafts, pinned cards and card choices on this Mac, and closes its chat windows.")
                #else
                Text("Crew forgets this session, the unsent drafts, pinned cards and card choices on this device.")
                #endif
            }
        }
    }

    private var leavingTitle: String {
        guard let leaving else { return "" }
        if leaving.connection.state == .signedOut { return String(localized: "Remove \(leaving.name)?") }
        return String(localized: "Sign out of \(servers.hasSeveral ? leaving.name : leaving.connection.identity?.server.host() ?? leaving.name)?")
    }

    @ViewBuilder
    private func actions(for server: Server) -> some View {
        #if os(macOS)
        HStack(spacing: 8) {
            modelsButton(for: server)
            Spacer()
            if busy == server.id {
                ProgressView()
                    .controlSize(.small)
            }
            signOutButton(for: server)
        }
        #else
        modelsButton(for: server)
        signOutButton(for: server)
        #endif
    }

    private func modelsButton(for server: Server) -> some View {
        Button("Set Model for All Bots…") { settingModels = server }
            .disabled(server.connection.state != .connected || busy != nil)
    }

    private func signOutButton(for server: Server) -> some View {
        #if os(macOS)
        let role: ButtonRole? = nil
        #else
        let role: ButtonRole? = .destructive
        #endif
        return Button(server.connection.state == .signedOut ? "Remove…" : "Sign Out…", role: role) { leaving = server }
            .disabled(busy != nil)
    }

    private func leave(_ server: Server) async {
        busy = server.id
        await signOut(server)
        busy = nil
        #if os(macOS)
        if servers.isSignedOut { openWindow(id: "main") }
        #endif
    }
}

private struct ServerNameField: View {
    let connection: Connection

    @State private var name = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        LabeledContent("Name") {
            TextField("Name", text: $name, prompt: Text(connection.identity?.server.host() ?? ""))
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .focused($isFocused)
                .disabled(connection.session == nil)
        }
        .onAppear { name = connection.identity?.name ?? "" }
        .onSubmit(save)
        .onChange(of: isFocused) { if !isFocused { save() } }
        .onDisappear(perform: save)
    }

    private func save() {
        connection.rename(name.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

private struct ServerStatusLabel: View {
    let state: Connection.State

    var body: some View {
        if state == .connected {
            Text("\(Image(systemName: "checkmark.circle.fill")) Connected").foregroundStyle(.green)
        } else if state == .connecting {
            Text("Connecting…").foregroundStyle(.secondary)
        } else if state == .signedOut {
            Text("\(Image(systemName: "person.crop.circle.badge.exclamationmark")) Signed out").foregroundStyle(.orange)
        } else {
            Text("\(Image(systemName: "wifi.exclamationmark")) Can't reach server").foregroundStyle(.orange)
        }
    }
}

#if os(iOS)
struct ServersSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ServersForm()
                .navigationTitle("Servers")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", role: .confirm) { dismiss() }
                    }
                }
        }
    }
}
#endif
