#if os(macOS)
import SwiftUI

struct SettingsView: View {
    enum Pane: String {
        case account, notifications
    }

    @AppStorage("settingsPane") private var pane = Pane.account
    @Environment(PushCenter.self) private var push
    @Environment(Servers.self) private var servers

    var body: some View {
        let selection = Snapshot.requested == nil || Snapshot.isInteractive ? $pane : .constant([.settingsNotifications, .settingsNotificationsAsk].contains(Snapshot.requested) ? .notifications : .account)
        TabView(selection: selection) {
            Tab(servers.hasSeveral ? "Servers" : "Account", systemImage: servers.hasSeveral ? "server.rack" : "person.crop.circle", value: .account) {
                AccountSettings()
                    .frame(width: 480)
                    .frame(maxHeight: 720)
                    .scrollDisabled(servers.all.count < 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Tab("Notifications", systemImage: "bell.badge", value: .notifications) {
                NotificationSettings()
                    .environment([.settingsNotifications, .settingsNotificationsAsk].contains(Snapshot.requested) ? Snapshot.fixturePush : push)
                    .frame(width: 480)
                    .scrollDisabled(true)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct AccountSettings: View {
    @Environment(Servers.self) private var servers
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let isSignedOut = servers.all.allSatisfy { $0.connection.state == .signedOut }
        Group {
            if isSignedOut {
                ContentUnavailableView {
                    Label("Not Signed In", systemImage: "person.crop.circle.badge.xmark")
                } description: {
                    Text("Sign in from the Crew window.")
                } actions: {
                    Button("Show Crew Window") { openWindow(id: "main") }
                }
            } else {
                ServersForm()
            }
        }
        .onChange(of: isSignedOut) {
            if isSignedOut { openWindow(id: "main") }
        }
    }
}
#endif
