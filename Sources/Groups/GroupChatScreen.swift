import SwiftUI

struct GroupAvatar: View {
    let members: [Bot]
    let size: CGFloat

    @Environment(BotStore.self) private var bots

    var body: some View {
        let memberSize = (size * 0.7 / 4).rounded() * 4
        ZStack(alignment: .topLeading) {
            if members.isEmpty {
                Image(systemName: "person.2.fill")
                    .font(.system(size: size / 2))
                    .foregroundStyle(.secondary)
                    .frame(width: size, height: size)
            }
            ForEach(Array(members.prefix(2).enumerated()), id: \.element.id) { index, bot in
                BotAvatar(bot: bot, status: nil, photo: bots.photos[bot.id], size: memberSize)
                    .offset(x: CGFloat(index) * (size - memberSize), y: CGFloat(index) * (size - memberSize))
            }
        }
        .frame(width: size, height: size, alignment: .topLeading)
        .accessibilityElement()
        .accessibilityLabel(members.map(\.title).formatted(.list(type: .and)))
    }
}

struct GroupChatScreen: View {
    let room: Room
    @Binding var showsInspector: Bool
    let select: (Bot.ID) -> Void

    @Environment(Connection.self) private var connection
    @Environment(BotStore.self) private var bots
    @Environment(GroupStore.self) private var groups
    @Environment(ChatDrafts.self) private var drafts
    @State private var session: GroupSession?
    @State private var showsOffline = false

    init(room: Room, showsInspector: Binding<Bool>, session: GroupSession? = nil, select: @escaping (Bot.ID) -> Void) {
        self.room = room
        _showsInspector = showsInspector
        self.select = select
        _session = State(initialValue: session)
    }

    private var members: [Bot] {
        room.members.compactMap { member in bots.bots.first { $0.name == member.profile } }
    }

    private var offlineReason: String? {
        if connection.state == .connected || !showsOffline { return nil }
        if connection.state == .connecting { return String(localized: "Connecting…") }
        return String(localized: "Can't reach \(connection.session?.server.host() ?? String(localized: "the server"))")
    }

    var body: some View {
        ChatView(
            botName: room.name,
            avatar: GroupAvatar(members: members, size: 28),
            transcript: session?.transcript ?? Transcript(),
            emptyState: welcome,
            mentionable: members,
            draft: drafts.draft(for: room.selectionID),
            tray: drafts.tray(for: room.selectionID, limits: .room),
            features: groups.canAttach ? .attachments : [],
            request: session?.request,
            offlineReason: offlineReason,
            activity: session?.activity,
            pinKey: room.selectionID,
            actions: ChatActions(
                send: { text, files, _, _ in session?.send(text, attachments: files, thread: drafts.draft(for: room.selectionID).reply?.thread) },
                stop: { session?.stop() },
                openPersona: { showsInspector.toggle() },
                respond: { id, choice, _ in session?.respond(to: id, with: choice) },
                asksDenyReason: false,
                retry: { session?.retry($0) },
                continueDiscussion: { session?.continueDiscussion($0) },
                reply: reply
            )
        )
        .environment(\.attachmentSource, session)
        #if os(iOS)
        .navigationDestination(isPresented: $showsInspector) {
            GroupInspector(room: room, isPresented: $showsInspector, context: session?.context, routingModes: session?.driver.routingModes, select: select)
        }
        #endif
        .task(id: connection.gateway.map(ObjectIdentifier.init)) {
            guard let gateway = connection.gateway else { return }
            let session = GroupSession(room: room, gateway: gateway)
            self.session = session
            await session.run()
        }
        .task(id: connection.state == .connected) {
            showsOffline = false
            guard connection.state != .connected else { return }
            try? await Task.sleep(for: .seconds(2))
            showsOffline = !Task.isCancelled
        }
        .alert(session?.failureIsTransient == true ? "Still Checking" : "Something Went Wrong", isPresented: Binding(get: { session?.failure != nil }, set: { if !$0 { session?.failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(session?.failure ?? "")
        }
        .id(room.id)
    }

    private func reply(to id: Turn.ID) {
        guard let target = session?.reply(to: id, title: { profile in bots.bots.first { $0.name == profile }?.title }) else { return }
        let draft = drafts.draft(for: room.selectionID)
        draft.text = target.addressing(draft.text, replacing: draft.reply)
        draft.reply = target
    }

    private var welcome: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(room.members, id: \.memberID) { member in
                    let bot = bots.bots.first { $0.name == member.profile }
                    VStack(spacing: 8) {
                        if let bot {
                            BotAvatar(bot: bot, status: nil, photo: bots.photos[bot.id], size: 48)
                        } else {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 48))
                                .foregroundStyle(.secondary)
                                .frame(width: 48, height: 48)
                        }
                        Text(bot?.title ?? member.displayName ?? member.memberID)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .frame(width: 52)
                }
            }
            let purpose = session?.context?.purpose ?? ""
            VStack(spacing: 4) {
                Text(room.name)
                    .font(.title3.bold())
                Text(purpose.isEmpty ? String(localized: "Say hello to start the conversation.") : purpose)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(16)
    }
}
