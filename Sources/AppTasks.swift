import SwiftUI

struct AppTasks: ViewModifier {
    let server: Server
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
            .modifier(ServerTasks(server: server, owns: owns, scenePhase: scenePhase))
            .onChange(of: scenePhase) { _, new in
                guard owns, new == .active, Snapshot.requested == nil else { return }
                Task { await push.removeStalePayments() }
            }
            #if os(macOS)
            .onChange(of: owns ? push.pendingRoute : nil, initial: true) { _, route in
                guard let route else { return }
                guard scenes.chatWindows.contains(route.selectionID) else { return openWindow(id: "main") }
                push.pendingRoute = nil
                if route.kind == "payment", let requestID = route.requestID { server.chats.expectPayment(requestID, for: route.profile) }
                openWindow(value: route.profile)
            }
            .task(id: owns) {
                guard owns else { return }
                await Snapshot.signOutAfterChatWindow(server.connection, scenes)
            }
            #endif
    }
}
