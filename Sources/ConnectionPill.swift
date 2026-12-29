import SwiftUI

private struct Trouble {
    let title: String
    let detail: String
    let isConnecting: Bool
    let expired: Server?
    let unreachable: [Server]

    init(_ servers: Servers) {
        let expired = servers.all.first { $0.connection.state == .signedOut }
        let unreachable = servers.all.filter { $0.connection.state == .unreachable }
        let affected = expired.map { [$0] } ?? (unreachable.isEmpty ? servers.all.filter { $0.connection.state == .connecting } : unreachable)
        let name = affected.count == 1 && servers.hasSeveral ? affected[0].connection.identity?.name : nil
        self.expired = expired
        self.unreachable = unreachable
        isConnecting = expired == nil && unreachable.isEmpty
        title = if expired != nil {
            name.map { String(localized: "Signed out of \($0)") } ?? String(localized: "Signed out")
        } else if isConnecting {
            String(localized: "Connecting…")
        } else if unreachable.count > 1 {
            String(localized: "Can't reach \(unreachable.count) servers")
        } else {
            name.map { String(localized: "Can't reach \($0)") } ?? String(localized: "Can't reach server")
        }
        detail = affected.count > 1 ? affected.map(\.name).formatted(.list(type: .and)) : affected.first?.connection.identity?.server.host() ?? ""
    }

    func retry() {
        for server in unreachable { server.connection.retry() }
    }
}

struct ConnectionPill: View {
    let onSignIn: (Server) -> Void

    @Environment(Servers.self) private var servers

    var body: some View {
        let trouble = Trouble(servers)
        HStack(spacing: 12) {
            Group {
                if trouble.isConnecting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: trouble.expired == nil ? "wifi.exclamationmark" : "person.crop.circle.badge.exclamationmark")
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(trouble.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Text(trouble.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .layoutPriority(1)
            Spacer(minLength: 8)
            Group {
                if let expired = trouble.expired {
                    Button("Sign In") { onSignIn(expired) }
                } else {
                    Button("Retry", action: trouble.retry)
                        .disabled(trouble.isConnecting)
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .fixedSize()
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background { Color.clear.glassEffect(in: .capsule) }
        #if os(iOS)
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        #else
        .padding(12)
        #endif
    }
}

struct ConnectionBadge: View {
    let onSignIn: (Server) -> Void

    @Environment(Servers.self) private var servers

    var body: some View {
        let trouble = Trouble(servers)
        Button {
            if let expired = trouble.expired { onSignIn(expired) } else { trouble.retry() }
        } label: {
            Group {
                if trouble.isConnecting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: trouble.expired == nil ? "wifi.exclamationmark" : "person.crop.circle.badge.exclamationmark")
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: 36, height: 36)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(trouble.isConnecting)
        .glassEffect(in: .circle)
        .help(Text(verbatim: "\(trouble.title), \(trouble.detail)"))
        .accessibilityLabel(Text(verbatim: trouble.title))
        .accessibilityValue(Text(verbatim: trouble.detail))
        .accessibilityHint(trouble.isConnecting ? Text(verbatim: "") : trouble.expired == nil ? Text("Retry") : Text("Sign In"))
        .padding(12)
    }
}
