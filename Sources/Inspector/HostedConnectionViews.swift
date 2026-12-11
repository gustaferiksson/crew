import AuthenticationServices
import SwiftUI

struct HostedLogo: View {
    let app: HostedApp

    #if os(macOS)
    @State private var logo: Image?
    #endif

    var body: some View {
        #if os(macOS)
        if let logo {
            logo
                .resizable()
                .scaledToFit()
                .padding(4)
                .frame(width: 28, height: 28)
                .background(.white, in: .rect(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.separator))
                .accessibilityHidden(true)
        } else {
            ConnectionIcon(name: app.name)
                .task(id: app.logoURL) { await loadLogo() }
        }
        #else
        ConnectionIcon(name: app.name)
        #endif
    }

    #if os(macOS)
    private func loadLogo() async {
        guard let url = app.logoURL, url.scheme == "https", let (data, _) = try? await URLSession.shared.data(from: url), let image = NSImage(data: data) else { return }
        logo = Image(nsImage: image)
    }
    #endif
}

struct HostedAppRow: View {
    let app: HostedApp
    let state: HostedState

    var body: some View {
        HStack(spacing: 12) {
            HostedLogo(app: app)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .lineLimit(1)
                Text(app.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            switch state {
            case .connected:
                Text("Connected")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            case .pending, .needsSignIn:
                Text("Needs Sign-In")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            case .available:
                EmptyView()
            }
        }
    }
}

struct HostedAppPage: View {
    let app: HostedApp
    let bot: Bot
    let store: HostedStore
    let done: () -> Void

    @Environment(Connection.self) private var connection
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private var state: HostedState {
        store.state(of: app)
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    HostedLogo(app: app)
                    Text(app.name)
                        .font(.headline)
                }
                Text(app.description)
            }
            Section {
                action
            } footer: {
                Text("Connections follow your Hermes account and are shared by every bot.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle(app.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            if state == .connected {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
        }
    }

    @ViewBuilder private var action: some View {
        switch store.attempts[app.slug] {
        case .starting:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Connecting…")
                    .foregroundStyle(.secondary)
            }
        case .waiting:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Waiting for sign-in…")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button("Cancel") { store.cancel(app) }
                    .buttonStyle(.borderless)
            }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
            connectButton("Try Again")
        case nil:
            switch state {
            case .connected:
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .available:
                connectButton("Connect")
            case .pending:
                connectButton("Finish Sign-In")
            case .needsSignIn(let reason):
                if let reason {
                    Text(reason)
                        .foregroundStyle(.secondary)
                }
                connectButton("Reconnect")
            }
        }
    }

    private func connectButton(_ title: LocalizedStringKey) -> some View {
        Button(title, action: connect)
            .disabled(connection.state != .connected)
    }

    private func connect() {
        guard let gateway = connection.gateway, let server = connection.session?.server else { return }
        let urlSession = connection.urlSession
        let webAuthenticationSession = webAuthenticationSession
        Task {
            await store.connect(app, gateway: gateway, profile: bot.name, server: server, urlSession: urlSession) { url in
                _ = try await webAuthenticationSession.authenticate(using: url, callback: .customScheme("crew-connections"), preferredBrowserSession: .shared, additionalHeaderFields: [:])
            }
        }
    }
}
