import SwiftUI

struct LoginView: View {
    private let server: Server?
    private let onSignedIn: () -> Void

    @Environment(Servers.self) private var servers
    @AppStorage("server") private var savedAddress = ""
    @AppStorage("username") private var savedUsername = ""
    @State private var name = ""
    @State private var address: String
    @State private var username: String
    @State private var password = ""
    @State private var isSigningIn = false
    @State private var failure: HermesError?

    init(server: Server?, onSignedIn: @escaping () -> Void = {}) {
        let known = server?.connection.identity
        let isFirst = server != nil && server?.key == nil
        self.server = server
        self.onSignedIn = onSignedIn
        _address = State(initialValue: (isFirst ? UserDefaults.standard.string(forKey: "server") : nil) ?? known?.server.absoluteString ?? "")
        _username = State(initialValue: (isFirst ? UserDefaults.standard.string(forKey: "username") : nil) ?? known?.username ?? "")
        _failure = State(initialValue: server?.connection.signInError)
    }

    var body: some View {
        Form {
            Section {
                if server == nil {
                    LabeledContent("Name") {
                        TextField("Name", text: $name, prompt: Text("Optional"))
                            .labelsHidden()
                    }
                }
                LabeledContent("Server") {
                    TextField("Server", text: $address, prompt: Text("hermes.example.com"))
                        .textContentType(.URL)
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        .labelsHidden()
                }
                LabeledContent("Username") {
                    TextField("Username", text: $username, prompt: Text("Required"))
                        .textContentType(.username)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        .labelsHidden()
                }
                LabeledContent("Password") {
                    SecureField("Password", text: $password, prompt: Text("Required"))
                        .textContentType(.password)
                        .labelsHidden()
                }
            } header: {
                VStack(spacing: 8) {
                    AvatarView(shape: .blob, color: "#ec4899", expression: .attentive, seed: "crew", size: 64)
                    if server != nil, !servers.hasSeveral {
                        Text("Crew")
                            .font(.largeTitle.bold())
                            .foregroundStyle(Color.primary)
                    }
                    Text(prompt)
                        .font(.body)
                        .foregroundStyle(Color.secondary)
                }
                .textCase(nil)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
            } footer: {
                VStack(alignment: .leading, spacing: 16) {
                    if case .unreachable = failure, let failure {
                        Label(failure.localizedDescription, systemImage: "wifi.exclamationmark")
                            .foregroundStyle(.orange)
                    } else if let failure {
                        Label(failure.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                    Button {
                        Task { await signIn() }
                    } label: {
                        Text(isSigningIn ? "Signing In…" : "Sign In")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .disabled(isSigningIn || address.isEmpty || username.isEmpty || password.isEmpty)
                }
                .padding(.top, 8)
            }
        }
        .formStyle(.grouped)
        .defaultScrollAnchor(.center)
        .scrollEdgeEffectHidden(true, for: .top)
        #if os(macOS)
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        #endif
        .onSubmit { Task { await signIn() } }
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var prompt: String {
        guard let server else { return String(localized: "Sign in to another Hermes server.") }
        return servers.hasSeveral ? String(localized: "Sign in to \(server.name) again.") : String(localized: "Sign in to your Hermes server.")
    }

    private func signIn() async {
        guard !isSigningIn else { return }
        isSigningIn = true
        defer { isSigningIn = false }
        failure = nil
        do {
            try await servers.signIn(to: address, username: username, password: password, name: name.trimmingCharacters(in: .whitespacesAndNewlines), as: server)
        } catch {
            failure = error as? HermesError ?? .invalidResponse
            return
        }
        if let server, server.key == nil {
            savedAddress = address
            savedUsername = username
        }
        password = ""
        onSignedIn()
    }
}

struct ServerLoginSheet: View {
    let server: Server?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LoginView(server: server) { dismiss() }
                .navigationTitle(server == nil ? "Add Server" : "Sign In")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", role: .cancel) { dismiss() }
                    }
                }
        }
        #if os(macOS)
        .frame(width: 440, height: 440)
        #endif
    }
}
