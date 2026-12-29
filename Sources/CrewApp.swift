import SwiftUI

@main
struct CrewApp: App {
    #if os(iOS)
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
    #else
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    #endif
    @State private var server = Server(
        connection: Snapshot.requested?.connection ?? Connection(),
        bots: Snapshot.requested?.bots ?? BotStore(),
        chats: Snapshot.requested?.chats ?? ChatSessions(),
        groups: [.groupChat, .groupChatPaused, .groupChatContext, .groupChatRoutine, .groupChatReply, .groupChatReplyPinned, .groupChatFiles, .groupWelcome, .groupInspector, .groupInspectorMembers, .sidebarCompact].contains(Snapshot.requested) ? GroupStore(fixture: [Snapshot.fixtureRoom]) : [.inspectorRooms, .inspectorRoutines, .editRoutine, .sidebarRooms].contains(Snapshot.requested) ? GroupStore(fixture: [Snapshot.fixtureRoom, Snapshot.fixtureRoomPair]) : GroupStore()
    )
    @State private var drafts = Snapshot.requested?.drafts ?? .shared
    @State private var dismissedDeliveries = Snapshot.requested == nil ? DismissedDeliveries() : DismissedDeliveries(fileURL: nil)
    @State private var pins = Snapshot.requested == nil ? ChatPins.shared : ChatPins(fixture: Snapshot.requested == .chatA2UIPinnedSheet ? ["default": ChatPins.Pin(seen: ChatPins.Seen(fingerprint: "", finishedAt: .distantFuture), pinned: "party-list")] : [:])
    @State private var cardState = Snapshot.requested == nil ? CardState.shared : UserDefaults.standard.string(forKey: "cardsFile").map { CardState(fileURL: URL.temporaryDirectory.appending(path: $0)) } ?? (Snapshot.requested == .chatA2UISaved ? ChatFixture.savedCards() : CardState(fileURL: nil))
    @State private var cardTimers = Snapshot.requested == nil ? CardTimers.shared : Snapshot.requested == .chatA2UITimer ? ChatFixture.timerStates() : CardTimers(fileURL: nil)
    @State private var roomLayout = Snapshot.requested == nil ? RoomLayout.shared : RoomLayout(fixture: Snapshot.requested?.roomLayout ?? [:])
    @State private var scenes = Scenes()
    #if os(iOS)
    @State private var updates = UpdateCheck()
    #endif
    @Environment(\.scenePhase) private var scenePhase

    #if os(macOS)
    init() {
        if Snapshot.requested != nil, !Snapshot.isInteractive { NSApplication.shared.setActivationPolicy(.accessory) }
    }
    #endif

    var body: some Scene {
        #if os(macOS)
        Window("Crew", id: "main") {
            crewEnvironment(RootView().task { await Snapshot.requested?.capture() })
        }
        .defaultSize(width: 960, height: 640)
        .commands {
            CommandGroup(after: .appInfo) {
                UpdateMenuItems(updater: appDelegate.updater)
            }
            CommandGroup(replacing: .newItem) {
                NewChatCommands(connection: server.connection, groups: server.groups, scenes: scenes)
                Divider()
                OpenChatWindowCommand()
            }
            SidebarCommands()
            CommandGroup(after: .sidebar) {
                ActiveNowCommand()
                InspectorCommand()
                PinnedCardCommand()
            }
        }
        WindowGroup("Chat", for: Bot.ID.self) { $id in
            crewEnvironment(BotChatWindow(id: id))
        }
        .defaultSize(width: 560, height: 640)
        .commandsRemoved()
        Settings {
            crewEnvironment(SettingsView())
        }
        #else
        WindowGroup {
            crewEnvironment(RootView().task { await Snapshot.requested?.capture() })
                .environment(\.openURL, .inAppBrowser)
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    await updates.checkOnForeground()
                }
        }
        #endif
    }

    private func crewEnvironment(_ content: some View) -> some View {
        content
            .modifier(AppTasks(server: server, scenePhase: scenePhase))
            .environment(server.connection)
            .environment(server.bots)
            .environment(server.chats)
            .environment(server.groups)
            .environment(drafts)
            .environment(pins)
            .environment(dismissedDeliveries)
            .environment(cardState)
            .environment(cardTimers)
            .environment(roomLayout)
            .environment(scenes)
            .environment(appDelegate.push)
            #if os(macOS)
            .environment(appDelegate.updater)
            #else
            .environment(updates)
            #endif
    }
}
