import SwiftUI

struct ServerPushRow: View {
    let server: Server

    @Environment(PushCenter.self) private var push

    var body: some View {
        let problem = problem
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(server.name) {
                Text("\(Image(systemName: problem == nil ? "checkmark.circle.fill" : "exclamationmark.circle.fill")) \(problem?.title ?? String(localized: "Registered"))")
                    .foregroundStyle(problem == nil ? .green : .orange)
            }
            if let detail = problem?.detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var problem: (title: String, detail: String?)? {
        let state = push.state(of: server)
        if server.connection.state == .signedOut { return (String(localized: "Not signed in"), String(localized: "Sign in to set up notifications.")) }
        if server.connection.state == .unreachable { return (String(localized: "Can't reach server"), String(localized: "Check your connection or VPN.")) }
        if state.status == .notInstalled { return (String(localized: "Not set up"), String(localized: "Install the crew-push plugin to get notifications when Crew is closed.")) }
        if case .registered(false) = state.status { return (String(localized: "APNs key missing"), String(localized: "The server has the plugin but no APNs key yet.")) }
        if case .unavailable(let reason) = state.status { return (String(localized: "Unavailable"), reason) }
        guard state.isPushing else { return (String(localized: "Checking…"), nil) }
        guard let plugin = state.plugin, plugin.features?.contains("rooms") != true else { return nil }
        return (String(localized: "Out of date"), String(localized: "crew-push \(plugin.pluginVersion) is too old for room notifications."))
    }
}
