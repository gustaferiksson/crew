import SwiftUI

struct ServerPicker: View {
    @Binding var selection: Server.ID?
    var needsRooms = false

    @Environment(Servers.self) private var servers

    var body: some View {
        if servers.hasSeveral {
            Section {
                Picker("Server", selection: $selection) {
                    ForEach(servers.all) { server in
                        let isOnline = server.connection.state == .connected
                        let hasRooms = !needsRooms || server.groups.isSupported
                        Text(!isOnline ? String(localized: "\(server.name) (offline)") : hasRooms ? server.name : String(localized: "\(server.name) (no rooms)"))
                            .tag(Optional(server.id))
                            .selectionDisabled(!isOnline || !hasRooms)
                    }
                }
            }
        }
    }
}
