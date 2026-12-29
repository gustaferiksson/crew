import SwiftUI

#if os(macOS)
private let tileAvatarSize: CGFloat = 56
#else
private let tileAvatarSize: CGFloat = 80
#endif

struct BotsView: View {
    @Environment(Servers.self) private var servers
    @Environment(RoomLayout.self) private var layout
    @Environment(PushCenter.self) private var push
    @Environment(ChatDrafts.self) private var drafts
    @Environment(ChatPins.self) private var pins
    @Environment(CardState.self) private var cardState: CardState?
    @Environment(CardTimers.self) private var cardTimers: CardTimers?
    @Environment(Scenes.self) private var scenes
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    @Environment(\.appearsActive) private var appearsActive
    #else
    @Environment(UpdateCheck.self) private var updates
    @State private var showsNotifications = false
    @State private var showsModelForAll = false
    @State private var showsServers = Snapshot.requested == .servers
    @State private var isAddingServer = false
    private let signOut = SignOut()
    #endif
    @State private var selection = Snapshot.requested?.selectedBot
    @State private var query = Snapshot.requested?.searchQuery ?? ""
    @State private var search = MessageSearch(fixture: Snapshot.requested?.searchHits)
    @State private var searchAttempt = 0
    @State private var focus = Snapshot.requested?.searchFocus
    @State private var reading = Snapshot.requested?.openedConversation
    @State private var isCreating = Snapshot.requested == .newBot
    @State private var isCreatingGroup = false
    @State private var creatingOn: Server.ID?
    @State private var signingIn: Server?
    @State private var deleting: Bot?
    @State private var toggles = 0
    @State private var filing: String?
    @State private var sectionName = ""
    @State private var failure: String?
    @State private var showsConnectionPill = false
    @State private var showsBot = Snapshot.requested == .layoutInspector
    @State private var models = ModelSwitcher()
    @State private var modelsBot: Bot.ID?
    @State private var isNarrow = false
    @State private var showsHidden = Snapshot.requested == .sidebarHidden
    @State private var favouritesScrolled: CGFloat = 0
    @State private var favouritesHeight: CGFloat = 0
    @State private var showsActiveOnly = [.sidebarActive, .sidebarActiveEmpty].contains(Snapshot.requested)
    @State private var now = Date.now
    @State private var columns = NavigationSplitViewVisibility.all
    #if os(macOS)
    @FocusState private var listFocused: Bool
    #endif

    var body: some View {
        let selected = servers.list.bots.first { $0.id == selection }
        let selectedRoom = servers.rooms.first { $0.selectionID == selection }
        let server = servers.server(of: selection ?? "")
        let creationServer = servers.all.first { $0.id == creatingOn } ?? servers.all[0]
        #if os(macOS)
        let inspector: Binding<Bool>? = selected == nil && selectedRoom == nil ? nil : $showsBot
        #endif
        NavigationSplitView(columnVisibility: $columns) {
            sidebar
        } detail: {
            NavigationStack {
                Group {
                    if let selected {
                        ChatScreen(bot: selected, models: models, showsBot: $showsBot, focus: focus) { selection = $0 }
                    } else if let selectedRoom {
                        GroupChatScreen(room: selectedRoom, showsInspector: $showsBot) { selection = $0 }
                    } else {
                        ContentUnavailableView("No Bot Selected", systemImage: "bubble.left.and.bubble.right", description: Text("Choose a bot to start chatting."))
                    }
                }
                .server(server)
                #if os(macOS)
                .toolbar {
                    if columns == .detailOnly {
                        ToolbarItem(placement: .navigation) {
                            Button("Show Sidebar", systemImage: "sidebar.left") { columns = .all }
                        }
                    }
                    ToolbarItem(placement: .navigation) { newChatButton }
                }
                #endif
            }
            .navigationSplitViewColumnWidth(min: 320, ideal: 640)
        }
        #if os(macOS)
        .inspector(isPresented: Binding(get: { showsBot && (selected != nil || selectedRoom != nil) }, set: { showsBot = $0 })) {
            Group {
                if let selected {
                    BotInspector(bot: selected, models: models, isPresented: $showsBot) { selection = $0 }
                        .id(selected.id)
                } else if let selectedRoom {
                    GroupInspector(room: selectedRoom, isPresented: $showsBot) { selection = $0 }
                        .id(selectedRoom.id)
                }
            }
            .server(server)
            .inspectorColumnWidth(min: inspectorWidth.min, ideal: inspectorWidth.ideal, max: inspectorWidth.max)
        }
        .onReceive(NotificationCenter.default.publisher(for: .measureInspector)) { showsBot = $0.object as? Bool ?? false }
        #endif
        .sheet(isPresented: $isCreating) {
            NewBotSheet(server: $creatingOn) { selection = $0 }
                .server(creationServer)
        }
        .sheet(isPresented: $isCreatingGroup) {
            NewGroupSheet(server: $creatingOn) { selection = $0.selectionID }
                .server(creationServer)
        }
        .sheet(item: $signingIn) { ServerLoginSheet(server: $0) }
        .modifier(BotDeletion(bot: $deleting) { id in
            drafts.clear(id)
            pins.clear(id)
            cardState?.clear(id)
            cardTimers?.clear(id)
            Task { await push.cancelTimers(chat: id) }
            if selection == id { selection = nil }
        })
        .alert("New Section", isPresented: Binding(get: { filing != nil }, set: { if !$0 { filing = nil } })) {
            TextField("Name", text: $sectionName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = sectionName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                let id = "sec-\(String(Int(Date.now.timeIntervalSince1970 * 1000), radix: 36))-\(String(Int.random(in: 0..<36 * 36 * 36 * 36 * 36), radix: 36))"
                if let room = servers.rooms.first(where: { $0.selectionID == filing }) {
                    layout.move(room, to: SectionTag(id: id, name: name))
                } else if let bot = servers.list.bots.first(where: { $0.id == filing }) {
                    perform(on: bot) { try await $0.move(bot, to: SectionTag(id: id, name: name), via: $1) }
                }
            }
        } message: {
            Text("Move \(servers.list.bots.first { $0.id == filing }?.title ?? servers.rooms.first { $0.selectionID == filing }?.name ?? "") to a new section.")
        }
        .alert("Something Went Wrong", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
        #if os(iOS)
        .alert("Software Update", isPresented: Binding(get: { updates.note != nil }, set: { if !$0 { updates.note = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(updates.note ?? "")
        }
        #endif
        .onChange(of: servers.list.bots.map(\.id)) { _, ids in
            if let selection, servers.server(of: selection).bots.isLoaded, !selection.hasPrefix("group:"), !ids.contains(selection) { self.selection = nil }
        }
        .onChange(of: servers.rooms.map(\.selectionID)) { old, ids in
            guard let selection, selection.hasPrefix("group:"), !ids.contains(selection) else { return }
            if old.contains(selection) || servers.all.allSatisfy(\.groups.isLoaded) { self.selection = nil }
        }
        .onChange(of: selected) { _, bot in
            if let bot { servers.server(of: bot.id).bots.markSeen(bot) }
        }
        .onChange(of: selection, initial: true) {
            push.show(selection)
            if focus?.bot != selection { focus = nil }
        }
        #if os(macOS)
        .onChange(of: appearsActive) {
            if appearsActive { push.show(selection) }
        }
        .focusedSceneValue(\.selectedBot, selected?.id)
        .focusedSceneValue(\.inspector, inspector)
        .focusedSceneValue(\.showsActiveOnly, isStrip ? nil : $showsActiveOnly)
        .onChange(of: scenes.newChat, initial: true, presentNewChat)
        #endif
        .sheet(item: $reading) { hit in
            if let bot = servers.list.bots.first(where: { $0.id == hit.bot }) {
                ConversationTranscript(
                    bot: bot,
                    conversation: Conversation(id: hit.session, title: hit.title, source: nil, startedAt: hit.conversationDate.timeIntervalSince1970, lastActive: nil),
                    focus: hit.snippet
                )
                .server(servers.server(of: bot.id))
            }
        }
        .onChange(of: push.pendingRoute, initial: true) { _, route in
            guard let route, !scenes.chatWindows.contains(route.selectionID) else { return }
            push.pendingRoute = nil
            #if os(macOS)
            openWindow(id: "main")
            #endif
            selection = route.selectionID
            if route.kind == "payment", let requestID = route.requestID { servers.server(of: route.selectionID).chats.expectPayment(requestID, for: route.selectionID) }
        }
        #if os(iOS)
        .onOpenURL { url in
            if let route = PushRoute(url: url) { push.pendingRoute = route }
        }
        .sheet(isPresented: $showsNotifications) {
            NotificationSettings()
        }
        .sheet(isPresented: $showsModelForAll) {
            ModelForAllBotsSheet()
        }
        .sheet(isPresented: $showsServers) { ServersSheet() }
        .sheet(isPresented: $isAddingServer) { ServerLoginSheet(server: nil) }
        #endif
        .task(id: [selected?.id, selected?.model, selected?.provider, server.connection.gateway.map { "\(ObjectIdentifier($0))" }]) {
            if modelsBot != selected?.id {
                models = ModelSwitcher()
                modelsBot = selected?.id
            }
            guard let selected, let gateway = server.connection.gateway else { return }
            await models.load(profile: selected.name, via: gateway)
        }
    }

    private var showsFavourites: Bool {
        query.isEmpty && !showsActiveOnly && !(servers.list.favourites.isEmpty && layout.pinned(servers.rooms).isEmpty)
    }

    private var isStrip: Bool {
        isNarrow && !showsBot
    }

    private var sidebar: some View {
        Group {
            if isStrip {
                sidebarList
                    .frame(width: stripWidth)
                    .scrollIndicators(.never)
            } else {
                sidebarList
                    #if os(macOS)
                    .focused($listFocused)
                    .task { listFocused = true }
                    .safeAreaBar(edge: .top) {
                        if showsFavourites {
                            favourites
                        }
                    }
                    #else
                    .contentMargins(.top, showsFavourites ? favouritesHeight : 0, for: .scrollContent)
                    .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                        favouritesScrolled = offset
                    }
                    .overlay(alignment: .top) {
                        if showsFavourites {
                            favourites
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { favouritesHeight = $0 }
                                .offset(y: -min(favouritesScrolled, favouritesHeight))
                                .frame(height: favouritesHeight, alignment: .top)
                                .mask { Rectangle().padding(.bottom, -500) }
                                .allowsHitTesting(favouritesScrolled < favouritesHeight)
                        }
                    }
                    #endif
                    .searchable(text: $query, placement: .sidebar, prompt: "Search")
            }
        }
        .frame(maxWidth: .infinity)
        #if os(macOS)
        .onGeometryChange(for: Bool.self) { $0.size.width < stripThreshold } action: { isNarrow = $0 }
        #endif
        .task(id: [query, "\(servers.all.map { $0.connection.state == .connected })", "\(searchAttempt)", "\(servers.list.bots.count)", "\(isStrip)"]) {
            guard !isStrip else { return }
            await search.run(query, in: servers.all.map { server in
                SearchScope(bots: server.bots.bots, server: server.connection.state == .connected ? server.connection.session?.server : nil, urlSession: server.connection.urlSession)
            })
        }
        .task(id: showsActiveOnly) {
            while showsActiveOnly && !Task.isCancelled {
                now = .now
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .task(id: servers.all.allSatisfy { $0.connection.state == .connected }) {
            showsConnectionPill = false
            guard !servers.all.allSatisfy({ $0.connection.state == .connected }) else { return }
            try? await Task.sleep(for: .seconds(2))
            showsConnectionPill = !Task.isCancelled
        }
        .navigationTitle("Crew")
        #if os(macOS)
        .toolbar {
            if !isStrip {
                ToolbarItem { activeToggle }
            }
        }
        // macOS 27 moves the system toggle into the toolbar overflow while the sidebar is hidden (#303).
        .toolbar(removing: columns == .detailOnly ? .sidebarToggle : nil)
        .navigationSplitViewColumnWidth(min: showsBot ? 240 : stripWidth, ideal: 320, max: 400)
        #else
        .navigationSplitViewColumnWidth(min: 240, ideal: 320, max: 400)
        #endif
    }

    private var sidebarList: some View {
        List(selection: $selection) {
            if isStrip {
                ForEach(servers.list.favourites) { stripTile(for: $0) }
                ForEach(layout.pinned(servers.rooms)) { stripTile(for: $0) }
                ForEach(sections) { section in
                    ForEach(rows(in: section)) { row in
                        if case .bot(let bot) = row {
                            stripTile(for: bot)
                        } else if case .group(let room) = row {
                            stripTile(for: room)
                        }
                    }
                }
            } else if query.isEmpty && showsActiveOnly {
                Section {
                    ForEach(activeBots) { row(for: $0) }
                    ForEach(activeRooms) { groupRow(for: $0) }
                }
                .listSectionSeparator(.hidden, edges: .top)
            } else if query.isEmpty {
                ForEach(sections) { section in
                    Section {
                        ForEach(rows(in: section)) { row in
                            if case .bot(let bot) = row {
                                self.row(for: bot)
                            } else if case .group(let room) = row {
                                groupRow(for: room)
                            }
                        }
                    } header: {
                        if let name = section.name { Text(name) }
                    }
                    .listSectionSeparator(.hidden, edges: .top)
                }
                if !servers.list.hidden.isEmpty {
                    Section {
                        if showsHidden {
                            ForEach(servers.list.hidden) { row(for: $0) }
                        }
                    } header: {
                        Button {
                            withAnimation { showsHidden.toggle() }
                        } label: {
                            HStack {
                                Text("Hidden")
                                Spacer()
                                if !showsHidden && servers.list.hasUnreadHidden {
                                    Circle()
                                        .fill(.tint)
                                        .frame(width: 8, height: 8)
                                        .accessibilityLabel("Unread")
                                }
                                Text(servers.list.hidden.count, format: .number)
                                Image(systemName: "chevron.right")
                                    .rotationEffect(.degrees(showsHidden ? 90 : 0))
                                    .accessibilityHidden(true)
                            }
                            #if os(macOS)
                            .padding(.trailing, 12)
                            #endif
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(showsHidden ? Text("Expanded") : Text("Collapsed"))
                    }
                    .listSectionSeparator(.hidden, edges: .top)
                }
            } else if !MessageSearch.isSearchable(query) {
                ForEach((servers.list.favourites + servers.list.sections.flatMap(\.bots) + servers.list.hidden).filter {
                    $0.title.localizedStandardContains(query) || $0.name.localizedStandardContains(query)
                        || $0.role?.localizedStandardContains(query) == true
                        || $0.canonicalSession?.preview?.localizedStandardContains(query) == true
                }) { bot in
                    row(for: bot)
                }
                ForEach(servers.rooms.filter { $0.name.localizedStandardContains(query) }) { groupRow(for: $0) }
            } else {
                if !matchingBots.isEmpty || !matchingRooms.isEmpty {
                    Section("Conversations") {
                        ForEach(matchingBots) { row(for: $0) }
                        ForEach(matchingRooms) { groupRow(for: $0) }
                    }
                    .listSectionSeparator(.hidden, edges: .top)
                }
                if !search.hits.isEmpty || search.phase != .done || search.failed > 0 {
                    Section("Messages") { messageResults }
                        .listSectionSeparator(.hidden, edges: .top)
                }
            }
        }
        .overlay {
            let isLoaded = servers.all.contains { $0.bots.isLoaded }
            if isLoaded && servers.list.bots.isEmpty {
                ContentUnavailableView("No Bots", systemImage: "person.2", description: Text(servers.hasSeveral ? "Your servers have no profiles yet." : "This server has no profiles yet."))
            } else if !isLoaded && servers.all.contains(where: { $0.connection.state == .connecting }) {
                ProgressView()
            } else if !isStrip && query.isEmpty && showsActiveOnly && activeBots.isEmpty && activeRooms.isEmpty {
                ContentUnavailableView {
                    Label("No Active Bots", systemImage: "line.3.horizontal.decrease")
                } description: {
                    Text("Bots that are working or wrote in the last 90 seconds show here.")
                } actions: {
                    Button("Show All Bots") { showsActiveOnly = false }
                }
            } else if !isStrip && MessageSearch.isSearchable(query) && search.phase == .done && search.hits.isEmpty && search.failed == 0 && matchingBots.isEmpty && matchingRooms.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: toggles)
        #if os(iOS)
        .listStyle(.plain)
        .scrollEdgeEffectStyle(VoiceMessage.shared.attributes == nil ? nil : .hard, for: .bottom)
        #else
        .contextMenu(forSelectionType: String.self) { ids in
            if ids.count == 1, let bot = ids.first.flatMap({ id in servers.list.bots.first { $0.id == id } }) {
                menu(for: bot)
            } else if ids.count == 1, let room = ids.first.flatMap({ id in servers.rooms.first { $0.selectionID == id } }) {
                menu(for: room)
            }
        } primaryAction: { ids in
            if ids.count == 1, let id = ids.first, servers.list.bots.contains(where: { $0.id == id }) { openWindow(value: id) }
        }
        #endif
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: 8) {
                #if os(iOS)
                if let version = updates.available, let url = updates.installURL {
                    Link(destination: url) {
                        Label("Install Crew \(version)", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.glassProminent)
                }
                VoiceIndicator(voice: .shared)
                #endif
                if showsConnectionPill && isStrip {
                    ConnectionBadge { signingIn = $0 }
                } else if showsConnectionPill {
                    ConnectionPill { signingIn = $0 }
                }
            }
        }
        #if os(iOS)
        .toolbar {
            ToolbarItem(placement: .bottomBar) { activeToggle }
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
            ToolbarItem(placement: .primaryAction) { newChatButton }
            ToolbarItem(placement: .primaryAction) {
                Menu("Account", systemImage: "person.crop.circle") {
                    Section {
                        Button("Notifications…", systemImage: "bell.badge") { showsNotifications = true }
                        Button(updates.isChecking ? "Checking for Updates…" : "Check for Updates", systemImage: "arrow.down.circle") {
                            Task { await updates.checkNow() }
                        }
                        .disabled(updates.isChecking)
                        Text("Crew \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))")
                        if !servers.hasSeveral {
                            Button("Set Model for All Bots…", systemImage: "cpu") { showsModelForAll = true }
                                .disabled(servers.all[0].connection.state != .connected)
                            Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                                Task { await signOut(servers.all[0]) }
                            }
                        }
                    } header: {
                        if !servers.hasSeveral { Text(servers.all[0].connection.session?.server.host() ?? "") }
                    }
                    if servers.hasSeveral {
                        Button("Servers…", systemImage: "server.rack") { showsServers = true }
                    } else {
                        Button("Add Server…", systemImage: "plus") { isAddingServer = true }
                    }
                }
            }
        }
        #endif
    }

    @ViewBuilder
    private var newChatButton: some View {
        let isOnline = servers.all.contains { $0.connection.state == .connected }
        if servers.all.contains(where: { $0.groups.isSupported }) {
            Menu("New Chat", systemImage: "square.and.pencil") {
                Button("New Bot", systemImage: "person.crop.circle.badge.plus") { startNewChat(.bot) }
                Button("New Room", systemImage: "person.2") { startNewChat(.group) }
            }
            .disabled(!isOnline)
        } else {
            Button("New Bot", systemImage: "square.and.pencil") { startNewChat(.bot) }
                .disabled(!isOnline)
        }
    }

    private func startNewChat(_ kind: Scenes.NewChat) {
        let candidates = ([servers.server(of: selection ?? "")] + servers.all).filter { kind == .bot || $0.groups.isSupported }
        creatingOn = (candidates.first { $0.connection.state == .connected } ?? candidates.first)?.id
        if kind == .bot { isCreating = true } else { isCreatingGroup = true }
    }

    #if os(macOS)
    private func presentNewChat() {
        guard let kind = scenes.takeNewChat(), !isCreating, !isCreatingGroup, reading == nil, deleting == nil, filing == nil, failure == nil else { return }
        startNewChat(kind)
    }
    #endif

    private var activeToggle: some View {
        Toggle("Active Now", systemImage: "line.3.horizontal.decrease", isOn: $showsActiveOnly)
            .help(showsActiveOnly ? "Show All Bots" : "Show Only Active Bots")
    }

    private var activeBots: [Bot] {
        (servers.list.favourites + servers.list.sections.flatMap(\.bots)).filter { bot in
            let server = servers.server(of: bot.id)
            return bot.id == selection || server.chats.isActive(bot, in: server.bots, at: now)
        }
    }

    private var activeRooms: [Room] {
        servers.rooms.filter { $0.selectionID == selection || now.timeIntervalSince($0.updatedAt) < 90 }
    }

    private var matchingBots: [Bot] {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return (servers.list.favourites + servers.list.sections.flatMap(\.bots) + servers.list.hidden).filter {
            $0.title.localizedStandardContains(name) || $0.name.localizedStandardContains(name) || $0.role?.localizedStandardContains(name) == true
        }
    }

    private var matchingRooms: [Room] {
        servers.rooms.filter { $0.name.localizedStandardContains(query.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    @ViewBuilder
    private var messageResults: some View {
        ForEach(search.hits) { hit in
            if let bot = servers.list.bots.first(where: { $0.id == hit.bot }) {
                Button {
                    focus = hit.isInBotChat ? SearchFocus(bot: hit.bot, snippet: hit.snippet) : nil
                    selection = hit.bot
                    if !hit.isInBotChat { reading = hit }
                } label: {
                    MessageHitRow(hit: hit, bot: bot, photo: servers.server(of: bot.id).bots.photos[bot.id], query: query, serverName: servers.distinguishingName(for: bot))
                }
                .buttonStyle(.plain)
                .server(servers.server(of: bot.id))
                .listRowInsets(EdgeInsets(top: rowPadding, leading: 0, bottom: rowPadding, trailing: 12))
            }
        }
        Group {
            if search.phase == .searching && search.hits.isEmpty {
                Label {
                    Text("Searching…")
                } icon: {
                    ProgressView()
                        .controlSize(.small)
                }
            } else if search.phase == .offline {
                Text("Connect to search messages.")
            } else if search.phase == .done && search.failed > 0 && search.failed == search.searched {
                HStack(spacing: 8) {
                    Text("Couldn't search messages.")
                    Button("Try Again") { searchAttempt += 1 }
                        .buttonStyle(.borderless)
                }
            } else if search.phase == .done && search.failed > 0 {
                Text("Some bots couldn't be searched.")
                    .font(.footnote)
            }
        }
        .foregroundStyle(.secondary)
        .listRowSeparator(.hidden)
        .selectionDisabled()
    }

    private var sections: [BotSection] {
        layout.sections(merging: servers.list.sections, rooms: servers.rooms)
    }

    private func rows(in section: BotSection) -> [ListRow] {
        let statuses = servers.list.statuses
        var rows = section.bots.map(ListRow.bot)
        for room in layout.rooms(in: section, of: servers.rooms) {
            let index = rows.firstIndex { row in
                guard case .bot(let bot) = row else { return false }
                return [BotStatus.idle, .failed].contains(statuses[bot.id] ?? .idle) && (bot.canonicalSession?.lastActive ?? .distantPast) < room.updatedAt
            }
            rows.insert(.group(room), at: index ?? rows.endIndex)
        }
        return rows
    }

    private func groupRow(for room: Room) -> some View {
        GroupRow(room: room, isOpen: selection == room.selectionID, unreachableServer: unreachableServer(of: room.selectionID))
            .server(servers.server(of: room.selectionID))
            .tag(room.selectionID)
            .listRowInsets(EdgeInsets(top: rowPadding, leading: 0, bottom: rowPadding, trailing: 12))
            #if os(iOS)
            .contextMenu { menu(for: room) }
            #endif
            .swipeActions(edge: .leading) {
                pinButton(for: room)
                    .labelStyle(.iconOnly)
                    .tint(.orange)
            }
    }

    private func stripTile(for bot: Bot) -> some View {
        let server = servers.server(of: bot.id)
        return BotStripTile(bot: bot, photo: server.bots.photos[bot.id], isOpen: selection == bot.id, serverName: servers.distinguishingName(for: bot), unreachableServer: unreachableServer(of: bot.id))
            .server(server)
            .tag(bot.id)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
    }

    private func stripTile(for room: Room) -> some View {
        StripTile(name: room.name) {
            GroupAvatar(members: room.members.compactMap { member in servers.server(of: room.selectionID).bots.bots.first { $0.name == member.profile } }, size: rowAvatarSize)
        }
        .server(servers.server(of: room.selectionID))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: room.name))
        .help(room.name)
        .accessibilityValue(selection != room.selectionID && drafts.preview(for: room.selectionID) != nil ? "Draft" : "")
        .tag(room.selectionID)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
    }

    private var favourites: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 12) {
            ForEach(servers.list.favourites) { bot in
                let server = servers.server(of: bot.id)
                let tile = { (isSelected: Bool) in
                    FavouriteTile(bot: bot, photo: server.bots.photos[bot.id], isSelected: isSelected, serverName: servers.distinguishingName(for: bot), unreachableServer: unreachableServer(of: bot.id))
                        .server(server)
                }
                Button {
                    selection = bot.id
                } label: {
                    tile(selection == bot.id)
                }
                .buttonStyle(.plain)
                .draggable(bot.id)
                .dropDestination(for: String.self) { ids, _ in
                    guard server.connection.state == .connected, let moved = server.bots.list.favourites.first(where: { $0.id == ids.first }) else { return false }
                    perform(on: bot) { try await $0.moveFavourite(moved, to: bot, via: $1) }
                    return true
                }
                #if os(macOS)
                .simultaneousGesture(TapGesture(count: 2).onEnded { openWindow(value: bot.id) })
                #endif
                #if os(iOS)
                .contextMenu {
                    menu(for: bot)
                } preview: {
                    tile(false)
                        .frame(width: 120)
                        .background(.background)
                }
                #else
                .contextMenu { menu(for: bot) }
                #endif
            }
            ForEach(layout.pinned(servers.rooms)) { room in
                Button {
                    selection = room.selectionID
                } label: {
                    FavouriteRoomTile(room: room, size: tileAvatarSize, isSelected: selection == room.selectionID)
                        .server(servers.server(of: room.selectionID))
                }
                .buttonStyle(.plain)
                .draggable(room.id)
                .dropDestination(for: String.self) { ids, _ in
                    guard let moved = layout.pinned(servers.rooms).first(where: { $0.id == ids.first }) else { return false }
                    layout.movePinned(moved, to: room, in: servers.rooms)
                    return true
                }
                #if os(iOS)
                .contextMenu {
                    menu(for: room)
                } preview: {
                    FavouriteRoomTile(room: room, size: tileAvatarSize, isSelected: false)
                        .server(servers.server(of: room.selectionID))
                        .environment(drafts)
                        .frame(width: 120)
                        .background(.background)
                }
                #else
                .contextMenu { menu(for: room) }
                #endif
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .animation(.default, value: servers.list.favourites.map(\.id) + layout.pinned(servers.rooms).map(\.id))
    }

    private func row(for bot: Bot) -> some View {
        let server = servers.server(of: bot.id)
        return BotRow(bot: bot, photo: server.bots.photos[bot.id], isOpen: selection == bot.id, serverName: servers.distinguishingName(for: bot), unreachableServer: unreachableServer(of: bot.id))
            .server(server)
            .tag(bot.id)
            .listRowInsets(EdgeInsets(top: rowPadding, leading: 0, bottom: rowPadding, trailing: 12))
            #if os(iOS)
            .contextMenu { menu(for: bot) }
            #endif
            .swipeActions(edge: .leading) {
                pinButton(for: bot)
                    .labelStyle(.iconOnly)
                    .tint(.orange)
            }
            .swipeActions(edge: .trailing) {
                hideButton(for: bot)
                    .labelStyle(.iconOnly)
            }
    }

    private func hideButton(for bot: Bot) -> some View {
        Button(bot.meta.hidden == true ? "Unhide" : "Hide", systemImage: bot.meta.hidden == true ? "eye" : "eye.slash") {
            if bot.meta.hidden != true && selection == bot.id { selection = nil }
            toggles += 1
            perform(on: bot) { try await $0.toggleHidden(bot, via: $1) }
        }
        .disabled(!isOnline(bot))
    }

    private func pinButton(for room: Room) -> some View {
        Button(layout.isPinned(room) ? "Unpin" : "Pin", systemImage: layout.isPinned(room) ? "pin.slash.fill" : "pin.fill") {
            toggles += 1
            layout.togglePin(room)
        }
    }

    private func pinButton(for bot: Bot) -> some View {
        Button(bot.meta.pinned == true ? "Unpin" : "Pin", systemImage: bot.meta.pinned == true ? "pin.slash.fill" : "pin.fill") {
            toggles += 1
            perform(on: bot) { try await $0.togglePin(bot, via: $1) }
        }
        .disabled(!isOnline(bot))
    }

    @ViewBuilder
    private func menu(for bot: Bot) -> some View {
        #if os(macOS)
        Button("Open in New Window", systemImage: "macwindow.badge.plus") { openWindow(value: bot.id) }
        Divider()
        #endif
        pinButton(for: bot)
        hideButton(for: bot)
        Group {
            Button("Duplicate", systemImage: "plus.square.on.square") {
                perform(on: bot) { selection = try await $0.duplicate(bot, via: $1) }
            }
            Menu("Move to Section", systemImage: "folder") {
                ForEach(sectionTags, id: \.self) { section in
                    Button(section.name) {
                        perform(on: bot) { try await $0.move(bot, to: section, via: $1) }
                    }
                    .disabled(section.id == bot.meta.sectionID)
                }
                Button("New Section…", systemImage: "folder.badge.plus") {
                    sectionName = ""
                    filing = bot.id
                }
                if bot.meta.sectionID != nil {
                    Divider()
                    Button("Remove from Section", systemImage: "folder.badge.minus") {
                        perform(on: bot) { try await $0.move(bot, to: nil, via: $1) }
                    }
                }
            }
            if !bot.isDefault {
                Divider()
                Button("Delete…", systemImage: "trash", role: .destructive) { deleting = bot }
            }
        }
        .disabled(!isOnline(bot))
    }

    @ViewBuilder
    private func menu(for room: Room) -> some View {
        pinButton(for: room)
        Menu("Move to Section", systemImage: "folder") {
            ForEach(sectionTags, id: \.self) { section in
                Button(section.name) { layout.move(room, to: section) }
                    .disabled(section.id == layout.section(of: room)?.id)
            }
            Button("New Section…", systemImage: "folder.badge.plus") {
                sectionName = ""
                filing = room.selectionID
            }
            if layout.section(of: room) != nil {
                Divider()
                Button("Remove from Section", systemImage: "folder.badge.minus") { layout.move(room, to: nil) }
            }
        }
    }

    private var sectionTags: [SectionTag] {
        layout.sectionTags(merging: servers.list.sectionTags, rooms: servers.rooms)
    }

    private func isOnline(_ bot: Bot) -> Bool {
        servers.server(of: bot.id).connection.state == .connected
    }

    private func unreachableServer(of chat: String) -> String? {
        let server = servers.server(of: chat)
        return servers.hasSeveral && server.connection.state == .unreachable ? server.name : nil
    }

    private func perform(on bot: Bot, _ action: @escaping (BotStore, Gateway) async throws -> Void) {
        let server = servers.server(of: bot.id)
        guard let gateway = server.connection.gateway else { return }
        Task {
            do {
                try await action(server.bots, gateway)
            } catch {
                failure = if case GatewayError.rpc(_, let message) = error { message } else { error.localizedDescription }
            }
        }
    }
}

private struct MessageHitRow: View {
    let hit: MessageHit
    let bot: Bot
    let photo: Image?
    let query: String
    let serverName: String?
    @Environment(\.displayScale) private var displayScale
    @Environment(BotStore.self) private var store
    @Environment(ChatSessions.self) private var chats

    @State private var matchedDate: Date?

    private var date: Date? {
        hit.isInBotChat ? matchedDate : hit.conversationDate
    }

    var body: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: dotGutter, height: 8)
            BotAvatar(bot: bot, status: chats.status(of: bot.id, in: store), photo: photo, size: rowAvatarSize)
                .environment(\.avatarsFollowPointer, true)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    BotNameLabel(title: bot.title, serverName: serverName, role: nil)
                    Spacer(minLength: 4)
                    if let date {
                        Text(date.rowLabel)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                if !hit.isInBotChat {
                    Text("in \(hit.title ?? String(localized: "Untitled"))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(hit.highlighted(query))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            #if os(macOS)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(.separator)
                    .frame(height: 1 / displayScale)
                    .padding(.trailing, -12)
                    .offset(y: rowPadding)
            }
            #endif
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .task(id: [hit.id, "\(chats.sessions[bot.id]?.transcript.turns.count ?? 0)"]) {
            guard hit.isInBotChat else { return }
            matchedDate = chats.sessions[bot.id]?.transcript.turn(matching: hit.snippet).map { $0.prompt?.sentAt ?? $0.finishedAt ?? $0.startedAt }
        }
    }
}

private enum ListRow: Identifiable {
    case bot(Bot)
    case group(Room)

    var id: String {
        switch self {
        case .bot(let bot): bot.id
        case .group(let room): room.selectionID
        }
    }
}

private struct GroupRow: View {
    let room: Room
    let isOpen: Bool
    let unreachableServer: String?
    @Environment(\.displayScale) private var displayScale
    @Environment(BotStore.self) private var store
    @Environment(ChatDrafts.self) private var drafts

    var body: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: dotGutter, height: 8)
            GroupAvatar(members: room.members.compactMap { member in store.bots.first { $0.name == member.profile } }, size: rowAvatarSize)
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(room.name)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    RowTime(date: room.updatedAt, unreachableServer: unreachableServer)
                        .font(.subheadline)
                        .lineLimit(1)
                }
                Group {
                    if !isOpen, let draft = drafts.preview(for: room.selectionID) {
                        Text("\(Text("Draft:").foregroundStyle(.red)) \(draft)")
                    } else {
                        Text(room.members.map { $0.displayName ?? $0.memberID }.formatted(.list(type: .and)))
                    }
                }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            #if os(macOS)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(.separator)
                    .frame(height: 1 / displayScale)
                    .padding(.trailing, -12)
                    .offset(y: rowPadding)
            }
            #endif
        }
    }
}

private struct FavouriteTile: View {
    let bot: Bot
    let photo: Image?
    let isSelected: Bool
    let serverName: String?
    let unreachableServer: String?
    @Environment(BotStore.self) private var store
    @Environment(ChatSessions.self) private var chats

    private var status: BotStatus {
        let status = chats.status(of: bot.id, in: store)
        return unreachableServer == nil || status == .unread ? status : .idle
    }

    var body: some View {
        VStack(spacing: 4) {
            BotAvatar(bot: bot, status: status, photo: photo, size: tileAvatarSize)
                .environment(\.avatarsFollowPointer, true)
                .overlay(alignment: .topLeading) {
                    if status == .unread {
                        Circle()
                            .fill(.tint)
                            .frame(width: 12, height: 12)
                            .padding(2)
                            .background(.background, in: .circle)
                    }
                }
            Text(bot.title)
                .font(.caption)
                .fontWeight(status == .unread ? .semibold : .regular)
                .lineLimit(1)
            Group {
                if case .waiting = status {
                    Text("Waiting").foregroundStyle(.orange)
                } else if status == .working {
                    Text("Working").foregroundStyle(.green)
                } else {
                    let caption = serverName ?? bot.role ?? " "
                    Text(unreachableServer == nil ? "\(caption)" : "\(Image(systemName: "wifi.exclamationmark")) \(caption)").fontWeight(.regular).foregroundStyle(.secondary)
                }
            }
            .font(.caption2.weight(.medium))
            .lineLimit(1)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.fill.quaternary.opacity(isSelected ? 1 : 0), in: .rect(cornerRadius: 12))
        .contentShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [bot.title, serverName ?? bot.role].compactMap { $0 }.joined(separator: ", ")))
        .accessibilityValue(statusValue)
    }

    private var statusValue: Text {
        if case .waiting = status { return Text("Waiting") }
        if status == .working { return Text("Working") }
        if status == .unread { return Text("Unread") }
        if let unreachableServer { return Text("Can't reach \(unreachableServer)") }
        return Text(verbatim: "")
    }
}
