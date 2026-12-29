import SwiftUI

struct ServerPicker: View {
    @Binding var selection: Server.ID?

    @Environment(Servers.self) private var servers

    var body: some View {
        if servers.hasSeveral {
            Section {
                Picker("Server", selection: $selection) {
                    ForEach(servers.all) { server in
                        Text(server.connection.state == .connected ? server.name : String(localized: "\(server.name) (offline)"))
                            .tag(Optional(server.id))
                            .selectionDisabled(server.connection.state != .connected)
                    }
                }
            }
        }
    }
}
