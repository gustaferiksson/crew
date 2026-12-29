import SwiftUI

struct NotificationSettings: View {
    @Environment(Servers.self) private var servers
    @Environment(PushCenter.self) private var push
    #if os(iOS)
    @Environment(\.dismiss) private var dismiss
    #endif
    @State private var testResult: String?
    @State private var isSending = false

    var body: some View {
        #if os(iOS)
        NavigationStack {
            form
                .navigationTitle("Notifications")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", role: .confirm) { dismiss() }
                    }
                }
        }
        #else
        form
        #endif
    }

    private var form: some View {
        @Bindable var push = push
        let working = servers.all.filter { push.state(of: $0).isPushing && $0.connection.state == .connected }
        return Form {
            Section {
                if listsServers {
                    ForEach(servers.all) { ServerPushRow(server: $0) }
                } else {
                    LabeledContent("Status") {
                        Text("\(Image(systemName: state.isPushing ? "checkmark.circle.fill" : "exclamationmark.circle.fill")) \(statusTitle)")
                            .foregroundStyle(state.isPushing ? .green : .orange)
                    }
                }
                if [.notDetermined, .provisional].contains(push.authorization) {
                    Button("Allow Banners and Sounds") {
                        Task {
                            await push.authorize()
                            for server in servers.all { await push.register(on: server) }
                        }
                    }
                }
                Button("Send Test Notification") {
                    Task {
                        isSending = true
                        do {
                            for server in working { try await push.sendTest(on: server) }
                            testResult = String(localized: "Sent. It should arrive in a few seconds.")
                        } catch {
                            testResult = error.localizedDescription
                        }
                        isSending = false
                    }
                }
                .disabled(working.isEmpty || isSending)
            } footer: {
                Text(testResult ?? statusDetail)
            }
            Section {
                Toggle("Replies", isOn: $push.prefs.replies)
                Toggle("Approvals", isOn: $push.prefs.approvals)
                Toggle("Questions", isOn: $push.prefs.questions)
                Toggle("Routines", isOn: $push.prefs.routines)
                Toggle("Show Previews", isOn: $push.prefs.previews)
            } header: {
                Text("Notify Me About")
            }
        }
        .formStyle(.grouped)
        .onAppear {
            guard Snapshot.requested == nil else { return }
            for server in servers.all {
                Task {
                    await push.register(on: server)
                    await push.refreshPlugin(on: server)
                }
            }
        }
        .onChange(of: push.prefs) {
            Task {
                for server in servers.all { await push.register(on: server) }
            }
        }
    }

    private var listsServers: Bool {
        servers.all.count > 1 && push.authorization != .denied
    }

    private var connection: Connection {
        servers.all[0].connection
    }

    private var state: PushState {
        push.state(of: servers.all[0])
    }

    private var statusTitle: String {
        #if os(macOS)
        if connection.state == .signedOut { return String(localized: "Not signed in") }
        if state.status == .unknown, connection.state == .unreachable { return String(localized: "Can't reach server") }
        #endif
        if state.status == .notAuthorized { return String(localized: "Not allowed") }
        if state.status == .notInstalled { return String(localized: "Not set up on server") }
        if case .registered(let configured) = state.status { return configured ? String(localized: "Registered") : String(localized: "APNs key missing") }
        if case .unavailable = state.status { return String(localized: "Unavailable") }
        return String(localized: "Checking…")
    }

    private var statusDetail: String {
        if listsServers {
            return servers.all.allSatisfy { push.state(of: $0).isPushing } ? "" : String(localized: "For servers that aren't registered, Crew notifies you while it's running.")
        }
        let fallback = String(localized: "Until then, Crew notifies you while it's running.")
        #if os(macOS)
        if connection.state == .signedOut { return String(localized: "Sign in to set up notifications.") }
        #endif
        if state.status == .notAuthorized { return String(localized: "Notifications are turned off for Crew in System Settings.") }
        if state.status == .notInstalled { return String(localized: "Install the crew-push plugin on \(connection.session?.server.host() ?? "the server") to get notifications when Crew is closed. \(fallback)") }
        if case .registered(false) = state.status { return String(localized: "The server has the plugin but no APNs key yet. \(fallback)") }
        if case .unavailable(let reason) = state.status { return "\(reason) \(fallback)" }
        guard state.isPushing, let plugin = state.plugin else { return "" }
        return String(localized: "crew-push \(plugin.pluginVersion) on \(connection.session?.server.host() ?? "the server"), \(plugin.devices) devices.")
    }
}
