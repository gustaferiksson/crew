import SwiftUI

struct AppTasks: ViewModifier {
    let servers: Servers
    let scenePhase: ScenePhase

    @Environment(PushCenter.self) private var push
    @Environment(Scenes.self) private var scenes
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif
    @State private var scene = UUID()

    func body(content: Content) -> some View {
        let owns = scenes.owner == scene
        content
            .onAppear { scenes.take(scene) }
            .onDisappear { scenes.release(scene) }
            .onChange(of: scenes.owner) { scenes.claim(scene) }
            .background {
                ForEach(servers.all) { server in
                    Color.clear.modifier(ServerTasks(server: server, owns: owns, scenePhase: scenePhase))
                }
            }
            .onChange(of: scenePhase) { _, new in
                guard owns, new == .active, Snapshot.requested == nil else { return }
                Task { await push.removeStalePayments() }
            }
            #if os(macOS)
            .onChange(of: owns ? push.pendingRoute : nil, initial: true) { _, route in
                guard let route else { return }
                guard scenes.chatWindows.contains(route.selectionID) else { return openWindow(id: "main") }
                push.pendingRoute = nil
                if route.kind == "payment", let requestID = route.requestID { servers.server(of: route.selectionID).chats.expectPayment(requestID, for: route.selectionID) }
                openWindow(value: route.selectionID)
            }
            .task(id: owns) {
                guard owns else { return }
                await Snapshot.signOutAfterChatWindow(servers.all[0].connection, scenes)
            }
            #endif
    }
}
