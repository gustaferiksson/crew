import SwiftUI

struct ServerTasks: ViewModifier {
    let server: Server
    let owns: Bool
    let scenePhase: ScenePhase

    @Environment(PushCenter.self) private var push

    func body(content: Content) -> some View {
        let isLive = owns && Snapshot.requested == nil
        let gateway = isLive ? server.connection.gateway.map(ObjectIdentifier.init) : nil
        content
            .task(id: isLive) {
                guard isLive else { return }
                await server.connection.monitorNetwork()
            }
            .task(id: gateway) {
                guard gateway != nil, let gateway = server.connection.gateway else { return }
                await server.bots.run(gateway, urlSession: server.connection.urlSession)
            }
            .task(id: gateway) {
                guard gateway != nil, let gateway = server.connection.gateway else { return }
                await server.groups.run(gateway)
            }
            .task(id: isLive && server.connection.state == .connected ? push.readiness : nil) {
                guard isLive, server.connection.state == .connected else { return }
                if [.notDetermined, .provisional].contains(push.authorization) { await push.authorize() }
                await push.register(on: server.connection)
            }
            .onChange(of: owns && !server.bots.clearedUnread.isEmpty, initial: true) {
                guard owns else { return }
                let cleared = server.bots.takeClearedUnread()
                Task {
                    for bot in cleared { await push.announceRead(of: bot, on: server.connection) }
                }
            }
            .onChange(of: server.bots.bots) {
                guard owns else { return }
                server.chats.sync(with: server.bots.bots, statuses: server.bots.liveStatuses)
            }
            #if os(iOS)
            .onChange(of: isLive && server.bots.isLoaded ? server.bots.voiceBots(on: server.name) : nil, initial: true) { _, bots in
                guard let bots else { return }
                publish(bots, of: server.key)
            }
            #endif
            .onChange(of: server.bots.liveStatuses) {
                guard owns else { return }
                server.chats.sync(with: server.bots.bots, statuses: server.bots.liveStatuses)
            }
            .onChange(of: server.bots.statuses) { old, new in
                guard owns else { return }
                push.notifyLocally(from: old, to: new, bots: server.bots.bots)
            }
            .onChange(of: owns && server.connection.state == .signedOut, initial: true) { _, isSignedOut in
                guard isSignedOut else { return }
                server.bots.reset()
                server.chats.reset()
                server.groups.reset()
            }
            .onChange(of: scenePhase) { old, new in
                guard owns else { return }
                server.bots.isForeground = new == .active
                #if os(iOS)
                if new == .background { return server.connection.suspend() }
                if old == .background { server.connection.retry() }
                #endif
            }
    }
}
