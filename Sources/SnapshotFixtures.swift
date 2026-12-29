import SwiftUI

extension Snapshot {
    var chatFixture: ChatFixture? {
        [.chat: .conversation, .chatHistory: .history, .chatEarlierLoading: .earlierLoading, .chatEarlierFailed: .earlierFailed, .chatSelection: .history, .chatTimestamps: .timestamps, .chatWorkLog: .workLog, .chatWorkLogTools: .workLogTools, .chatQuestion: .question, .chatQuestions: .questions, .chatQuestionsSnacks: .questionsSnacks, .chatQuestionLong: .questionLong, .chatQuestionExpired: .questionExpired, .chatOffline: .offline, .chatAttachments: .attachments, .chatDictation: .dictation, .chatVoice: .conversation, .chatMentions: .mentions, .chatSlash: .slash, .chatSlashOutput: .slashOutput, .composerLine: .composerLine, .composerLines: .composerLines, .composerRunning: .composerRunning, .composerRunningText: .composerRunningText, .chatSteer: .steer, .chatSteerTaken: .steerTaken, .chatWaiting: .waiting, .chatBusyElsewhere: .busyElsewhere, .chatSubagentWorking: .subagentWorking, .chatTeammateWaits: .teammateWaits, .chatTeammateWaitsFailed: .teammateWaitsFailed, .chatMentionPeek: .mentions, .chatMentionChat: .mentions, .chatAgentMessage: .agentMessage, .chatAgentMessageGroup: .agentMessageGroup, .chatRoutine: .routine, .chatDeliveryFailure: .deliveryFailure, .chatLimitFailure: .limitFailure, .chatA2UI: .a2ui, .chatA2UICards: .a2uiCards, .chatA2UIForm: .a2uiForm, .chatA2UITable: .a2uiTable, .chatA2UITableExpanded: .a2uiTableExpanded, .chatA2UIChart: .a2uiChart, .chatA2UIComponents: .a2uiComponents, .chatA2UIMap: .a2uiMap, .chatA2UICarousel: .a2uiCarousel, .chatA2UICarouselStates: .a2uiCarouselStates, .chatA2UIPinned: .a2uiPinned, .chatA2UIPinnedSheet: .a2uiPinnedSheet, .chatA2UIPinnedSeveral: .a2uiPinned, .chatA2UIExpanded: .a2uiExpanded,.chatA2UIProducts: .a2uiProducts, .chatA2UIUpdates: .a2uiUpdates, .chatA2UIStreaming: .a2uiStreaming, .chatA2UITableStreaming: .a2uiTableStreaming, .chatA2UIServings: .a2uiServings, .chatA2UIServingsScaled: .a2uiServingsScaled, .chatA2UISaved: .a2uiSaved, .chatReactions: .reactions, .chatMarkdownTable: .markdownTable, .chatMarkdownTableWide: .markdownTableWide, .chatA2UITimer: .a2uiTimer, .chatA2UIShopping: .a2uiShopping, .chatPayment: .payment, .chatPaymentHolding: .paymentHolding, .chatPaymentApproved: .paymentApproved, .chatPaymentLoading: .paymentLoading, .chatPaymentFailed: .paymentFailed, .chatPaymentUnverified: .paymentUnverified, .chatPaymentPunycode: .paymentPunycode, .chatPaymentCountdown: .paymentCountdown, .chatPaymentNotice: .paymentNotice, .chatPaymentOffer: .paymentOffer, .chatPaymentOfferHistory: .paymentOfferHistory, .chatPaymentReceipts: .paymentReceipts, .chatApprovalFolder: .approvalFolder, .chatApprovalSite: .approvalSite, .chatApprovalUnknown: .approvalUnknown, .chatApprovalSend: .approvalSend, .chatApprovalSendLong: .approvalSendLong, .chatApprovalSendCut: .approvalSendCut, .chatApprovalMcp: .approvalMcp, .chatApprovalOther: .approvalOther, .chatApprovalRename: .approvalRename, .chatApprovalCreate: .approvalCreate, .chatApprovalUpdate: .approvalUpdate, .chatApprovalSQL: .approvalSQL, .chatApprovalCommand: .approvalCommand, .chatApprovalOpaque: .approvalOpaque, .chatApprovalDetails: .approvalDetails][self]
    }

    #if os(iOS)
    var voiceFixture: VoiceAttributes.ContentState? {
        [.chatVoice, .sidebarVoice].contains(self) ? .init(phase: .recording) : nil
    }
    #endif

    var isSettings: Bool {
        #if os(macOS)
        if self == .servers { return true }
        #endif
        return [.settingsAccount, .settingsAccountSignedOut, .settingsNotifications, .settingsNotificationsAsk, .settingsNotificationsServers].contains(self)
    }

    static let fixturePush = PushCenter(
        fixture: [
            nil: PushState(status: .registered(apnsConfigured: true), plugin: PluginStatus(pluginVersion: "0.2.0", installId: "fixture", apnsConfigured: true, http2: true, devices: 2, features: ["rooms"])),
            "mini": PushState(status: .notInstalled),
            "studio": PushState(status: .registered(apnsConfigured: true), plugin: PluginStatus(pluginVersion: "0.7.0", installId: "studio", apnsConfigured: true, http2: true, devices: 1)),
        ],
        authorization: requested == .settingsNotificationsAsk ? .notDetermined : .authorized
    )

    var isShops: Bool {
        [.inspectorShops, .inspectorShopsEmpty, .inspectorShopsNoCard, .inspectorShopsSeveral, .addShop, .addShopError, .inspectorShopsUpdateError, .inspectorShopsCodeMismatch].contains(self) || isCardSheet
    }

    var isCardSheet: Bool {
        [.addCard, .addCardInvalid, .replaceCard, .addCardHTTP, .addCardCover].contains(self)
    }

    var inspectorTab: InspectorTab? {
        if isPasswords { return .passwords }
        if [.inspectorConnections, .addConnection, .addConnectionApp, .customConnection, .githubConnection, .connectionPage, .connectionPageMany, .connectionPageSignIn, .connectionAddTo, .connectionAddToResult, .inspectorVoice, .inspectorRooms].contains(self) { return .info }
        return [.inspectorInfo: .info, .inspectorPoked: .info, .inspectorGrumpy: .info, .inspectorTasks: .tasks, .inspectorRoutines: .routines, .inspectorRoutinesEmpty: .routines, .editRoutine: .routines][self]
    }

    var headerPose: EyePose? {
        [.inspectorPoked: EyePose.startled, .inspectorGrumpy: .grumpy][self]
    }

    var isPasswords: Bool {
        [.inspectorPasswords, .inspectorPasswordsEmpty, .inspectorPasswordsError, .inspectorPasswordsOffline, .inspectorPasswordsNarrow, .addLogin, .addLoginInvalid, .editLogin, .connectOnePassword].contains(self)
    }

    var servers: [Server] {
        if self == .settingsNotificationsServers {
            return [nil, "mini", "studio", "attic"].map { key in
                Server(fixture: Connection(fixture: key == "attic" ? .unreachable : .connected, server: URL(string: "https://\(key ?? "hermes").example.com")!), key: key, bots: BotStore(fixture: [], statuses: [:]))
            }
        }
        let first = Server(fixture: connection, bots: bots, chats: chats, groups: groups)
        guard [.sidebarServers, .servers, .newBotServers].contains(self) else { return [first] }
        let bot = { (name: String, minutesAgo: Double, preview: String, meta: BotMeta) in
            Bot(
                name: name, displayName: nil, description: nil, model: "claude-opus-4-5", isDefault: name == "default", hasAvatar: false,
                canonicalSession: CanonicalSession(
                    id: StoredSessionID(rawValue: "m-\(name)"), resolvedID: StoredSessionID(rawValue: "m-\(name)"), preview: preview,
                    lastActive: .now.addingTimeInterval(-minutesAgo * 60), messageCount: 4
                ),
                meta: meta, metaRevision: 1
            )
        }
        let mini = Server(
            fixture: Connection(fixture: self == .newBotServers ? .connected : .unreachable, server: URL(string: "http://100.64.0.12:9119")!, name: "Mac mini"), key: "mini",
            bots: BotStore(fixture: [
                bot("default", 1, "The nightly backup finished without errors.", BotMeta()),
                bot("quill", 8, "The transcript is ready.", BotMeta(title: "Quill", color: "#0ea5e9")),
                bot("home", 20, "Living room lights are off.", BotMeta(title: "Home", role: "Lights and Heating", color: "#22c55e", pinned: true)),
            ], statuses: ["default@mini": .working, "quill@mini": .unread], server: "mini")
        )
        return [first, mini]
    }

    private var groups: GroupStore {
        if [.groupChat, .groupChatPaused, .groupChatContext, .groupChatRoutine, .groupChatReply, .groupChatReplyPinned, .groupChatFiles, .groupWelcome, .groupInspector, .groupInspectorMembers, .sidebarCompact].contains(self) { return GroupStore(fixture: [Snapshot.fixtureRoom]) }
        if [.inspectorRooms, .inspectorRoutines, .editRoutine, .sidebarRooms].contains(self) { return GroupStore(fixture: [Snapshot.fixtureRoom, Snapshot.fixtureRoomPair]) }
        return GroupStore()
    }

    var connection: Connection {
        let server = URL(string: "https://hermes.example.com")!
        if self == .loginUnreachable {
            return Connection(fixture: .signedOut, server: server, signInError: .unreachable(host: "hermes.example.com"))
        }
        if isPasswords {
            return Connection(fixture: self == .inspectorPasswordsOffline ? .unreachable : .connected, server: server, crewPush: PluginStatus(pluginVersion: "0.6.0", installId: "fixture", apnsConfigured: true, http2: true, devices: 2, features: ["payments", "card", "card_vault"], gate: true))
        }
        if isShops || chatFixture?.isPayment == true {
            return Connection(fixture: .connected, server: self == .addCardHTTP ? URL(string: "http://hermes.local:9119")! : server, crewPush: PluginStatus(pluginVersion: "0.5.0", installId: "fixture", apnsConfigured: true, http2: true, devices: 2, features: ["payments", "card"], gate: true))
        }
        if [.sidebar, .sidebarServers, .servers, .addServer, .newBotServers, .sidebarRooms, .sidebarVoice, .sidebarHidden, .sidebarActive, .sidebarActiveEmpty, .sidebarFlat, .sidebarCompact, .sidebarDraft, .sidebarSearch, .searchResult, .otherConversation, .layout, .layoutInspector, .readme, .chatWindow, .chatWindowInspector, .chatWindowMissing, .inspectorLook, .inspectorLookPortrait, .inspectorLookGenerating, .profileSkills, .botPage, .chatOptions, .notifications, .newBot, .newBotAdvanced, .modelForAllBots, .modelForAllBotsRunning, .modelForAllBotsFailed, .modelForAllBotsOne, .newGroup, .settingsAccount, .settingsNotifications, .settingsNotificationsAsk, .groupChat, .groupChatPaused, .groupChatContext, .groupChatRoutine, .groupChatReply, .groupChatReplyPinned, .groupChatFiles, .groupWelcome, .groupInspector, .groupInspectorMembers].contains(self) || chatFixture != nil || inspectorTab != nil { return Connection(fixture: .connected, server: server) }
        if self == .unreachable { return Connection(fixture: .unreachable, server: server) }
        if self == .connecting { return Connection(fixture: .connecting, server: server) }
        return Connection(fixture: .signedOut, server: server)
    }

    var bots: BotStore {
        let bot = { (name: String, minutesAgo: Double, preview: String, meta: BotMeta) in
            Bot(
                name: name, displayName: nil, description: name == "scout" ? "Finds flights, trains and hotels, and keeps an eye on prices." : nil, model: "claude-opus-4-5", isDefault: name == "default", hasAvatar: name == "scout",
                canonicalSession: self == .sidebarCompact && name == "forge" ? nil : CanonicalSession(
                    id: StoredSessionID(rawValue: "s-\(name)"), resolvedID: StoredSessionID(rawValue: "s-\(name)"), preview: preview,
                    lastActive: .now.addingTimeInterval(-minutesAgo * 60), messageCount: 12
                ),
                meta: meta, metaRevision: 1
            )
        }
        if self == .modelForAllBotsOne {
            return BotStore(fixture: [bot("default", 3, "Done.", BotMeta())], statuses: [:])
        }
        if self == .sidebarFlat || self == .sidebarActiveEmpty {
            return BotStore(fixture: [
                bot("default", 3, "Done. The release notes are in the shared folder.", BotMeta()),
                bot("scout", 90, "Found three flights under 2 000 kr for the weekend.", BotMeta(title: "Scout", color: "#38bdf8")),
                bot("quill", 60 * 30, "Draft two is ready for review.", BotMeta(title: "Quill", color: "#ec4899")),
                bot("ghost", 1, "Hidden until someone unhides it.", BotMeta(title: "Ghost", color: "#8e8e93", hidden: true)),
            ], statuses: ["scout": .unread, "ghost": .unread])
        }
        if self == .readme {
            let sinceClock = Date.now.timeIntervalSince(Snapshot.statusBarClock) / 60
            return BotStore(fixture: [
                bot("default", sinceClock + 25, "Your inbox is clear. Two invoices are waiting for approval.", BotMeta(pinned: true)),
                bot("ada", sinceClock + 60 * 2, "The survey results are summarised in a one-page brief.", BotMeta(title: "Ada Lovelace", role: "Research", color: "#8b5cf6", pinned: true)),
                bot("scout", sinceClock + 60 * 5, "Found three direct flights to Lisbon for the long weekend.", BotMeta(title: "Scout", role: "Travel Planner", color: "#38bdf8", pinned: true)),
                bot("chef", sinceClock + 2, ChatFixture.readmeReply, BotMeta(title: "Chef", color: "#f59e0b", sectionID: "home", sectionName: "Home")),
                bot("pixel", sinceClock + 60 * 24 * 2, "Resized the screenshots for the App Store listing.", BotMeta(title: "Pixel", sectionID: "home", sectionName: "Home")),
                bot("forge", sinceClock + 60 * 3, "Version 0.4.2 is published and tagged.", BotMeta(title: "Forge", color: "#f97316", sectionID: "work", sectionName: "Work")),
                bot("atlas", sinceClock + 60 * 6, "Tuesday's standup notes are filed.", BotMeta(title: "Atlas", color: "#14b8a6", sectionID: "work", sectionName: "Work")),
                bot("ledger", sinceClock + 60 * 26, "October expenses match the bank statement.", BotMeta(title: "Ledger", color: "#22c55e", sectionID: "work", sectionName: "Work")),
            ], statuses: [:], photos: Snapshot.samplePhoto.map { ["scout": $0] } ?? [:])
        }
        if self == .sidebarHidden {
            return BotStore(fixture: [
                bot("default", 3, "Done. The release notes are in the shared folder.", BotMeta(pinned: true)),
                bot("scout", 90, "Found three flights under 2 000 kr for the weekend.", BotMeta(title: "Scout", color: "#38bdf8")),
                bot("ghost", 1, "Hidden until someone unhides it.", BotMeta(title: "Ghost", color: "#8e8e93", hidden: true)),
                bot("quill", 60 * 30, "Draft two is ready for review.", BotMeta(title: "Quill", color: "#ec4899", pinned: true, hidden: true)),
            ], statuses: ["ghost": .unread])
        }
        return BotStore(fixture: [
            bot("default", 2, "Summarised the inbox: two invoices need approval.", BotMeta(pinned: true)),
            bot("ada", 12, "Running the migration dry run now.", BotMeta(title: "Ada Lovelace", role: "Head of Research and Analytics", color: "#8b5cf6", pinned: true)),
            bot("scout", 45, "Found three flights under 2 000 kr for the weekend.", BotMeta(title: "Scout", role: "Travel Planner", color: "#38bdf8", pinned: true)),
            bot("forge", 5, "Can I run `npm publish` for 0.4.2?", BotMeta(title: "Forge", role: "Release Engineer", color: "#f97316", sectionID: "work", sectionName: "Work")),
            bot("ledger", 60 * 26, "Q3 numbers reconciled against the bank export.", BotMeta(title: "Ledger", role: "Bookkeeper and Finance Controller", color: "#22c55e", sectionID: "work", sectionName: "Work")),
            bot("atlas", 60 * 3, "Tuesday's standup notes are filed.", BotMeta(title: "Atlas", color: "#14b8a6", sectionID: "work", sectionName: "Work")),
            bot("chef", 60 * 24 * 3, "Shopping list for the week is in Reminders.", BotMeta(title: "Chef", color: "#f59e0b", sectionID: "home", sectionName: "Home")),
            bot("quill", 60 * 24 * 12, "Draft two is ready for review.", BotMeta(title: "Quill", color: "#ec4899")),
            bot("ghost", 1, "Hidden until someone unhides it.", BotMeta(title: "Ghost", color: "#8e8e93", hidden: true)),
            bot("pixel", 60 * 24 * 40, "Resized the screenshots for the App Store listing.", BotMeta(title: "Pixel", sectionID: "home", sectionName: "Home")),
        ], statuses: ["scout": .working, "forge": .waiting(.approval), "atlas": .unread, "default": .unread, "chef": .failed], photos: Snapshot.samplePhoto.map { ["scout": $0] } ?? [:])
    }

    var pins: [String: ChatPins.Pin] {
        let kept = { (surface: String) in ChatPins.PinnedCard(surface: surface, pinnedAt: .now, blocks: []) }
        switch self {
        case .chatA2UIPinnedSheet: return ["default": ChatPins.Pin(seen: ChatPins.Seen(fingerprint: "", finishedAt: .distantFuture), cards: [kept("party-list")])]
        case .chatA2UIPinnedSeveral: return ["default": ChatPins.Pin(cards: ["party-list", "pancakes-checklist", "sodermalm-coffee-picks"].map(kept))]
        default: return [:]
        }
    }

    var drafts: ChatDrafts {
        ChatDrafts(fixture: [.sidebarDraft, .sidebarCompact].contains(self) ? [
            "ledger": "Can you also check the trains from Bodø on Friday, and whether the night train has sleeper cabins left?",
            "forge": "Yes, go ahead",
        ] : [:])
    }

    var selectedBot: Bot.ID? {
        #if os(iOS)
        if self == .readme { return nil }
        #endif
        return [.layout: "ada", .readme: "chef", .layoutInspector: "pixel", .sidebarCompact: "forge", .searchResult: "default", .chatWindow: "ada", .chatWindowInspector: "ada", .chatWindowMissing: "gone"][self]
    }

    var searchQuery: String? {
        [.sidebarSearch: "boat", .searchResult: "boat", .otherConversation: "boat"][self]
    }

    var searchFocus: SearchFocus? {
        guard self == .searchResult, let hit = searchHits?.first else { return nil }
        return SearchFocus(bot: hit.bot, snippet: hit.snippet)
    }

    var openedConversation: MessageHit? {
        guard self == .otherConversation else { return nil }
        return searchHits?.first { !$0.isInBotChat }
    }

    var searchHits: [MessageHit]? {
        guard searchQuery != nil else { return nil }
        let roster = bots.bots
        let hit = { (bot: String, session: String, title: String, role: String, hoursAgo: Double, snippet: String) in
            roster.first { $0.id == bot }.flatMap { found in
                MessageHit(bot: found, match: SessionMatch(
                    sessionId: StoredSessionID(rawValue: session), lineageRoot: nil, title: title, snippet: snippet, role: role,
                    lastActive: Date.now.addingTimeInterval(-hoursAgo * 3600).timeIntervalSince1970, sessionStarted: nil, startedAt: nil
                ))
            }
        }
        return [
            hit("default", "s-default", "Bot Chat", "assistant", 0.05, "...Trail shoes with grip; the rock is slick when wet\n- Headlamp, daylight is only about **8 hours**\n- Dry bag for the >>>boat<<< trip\n\n> Book the >>>boat<<< early; tours thin out after the season ends."),
            hit("scout", "s-scout-reine", "Ferries around Reine", "assistant", 20, "The Reine to Vindstad >>>boat<<< runs twice a day until the end of October, so plan the Bunes beach hike around the 10:15 departure..."),
            hit("chef", "s-chef", "Bot Chat", "user", 50, "Pack something for a >>>boat<<< picnic on Saturday, nothing that needs a fridge"),
            hit("ledger", "s-ledger-q3", "Q3 expenses", "assistant", 24 * 9, "...the >>>boat<<< rental in Lofoten (1 450 kr) is filed under travel, not entertainment."),
        ].compactMap(\.self)
    }

    var chats: ChatSessions {
        if self == .chatMentionChat, let scout = bots.bots.first(where: { $0.id == "scout" }) {
            let asked = Date.now.addingTimeInterval(-5 * 60)
            let turn = Turn(
                id: "s1", prompt: Prompt(text: "Keep an eye on flight prices to Lofoten for March.", sentAt: asked.addingTimeInterval(-3600)),
                reply: "Watching. The cheapest right now is SAS on Friday at 07:10 for 1 840 kr.", status: .complete,
                startedAt: asked.addingTimeInterval(-3600), finishedAt: asked.addingTimeInterval(-3590)
            )
            return ChatSessions(fixture: ["scout": ChatSession(fixture: scout, transcript: Transcript(turns: [turn]), todos: [])])
        }
        if self == .readme, let chef = bots.bots.first(where: { $0.id == "chef" }) {
            return ChatSessions(fixture: ["chef": ChatSession(fixture: chef, transcript: Transcript(turns: ChatFixture.readmeTurns(Snapshot.statusBarClock)), todos: [])])
        }
        guard let id = selectedBot ?? (self == .sidebarSearch ? "default" : nil), let bot = bots.bots.first(where: { $0.id == id }) else { return ChatSessions() }
        return ChatSessions(fixture: [id: ChatSession(fixture: bot, transcript: ChatFixture.history.transcript, todos: [], context: ContextUsage(used: 277_700, window: 1_000_000))])
    }

    static let statusBarClock = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now

    static var samplePhoto: Image? {
        let renderer = ImageRenderer(content:
            LinearGradient(colors: [.orange, .pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay { Image(systemName: "mountain.2.fill").font(.system(size: 40)).foregroundStyle(.white) }
                .frame(width: 96, height: 96)
        )
        renderer.scale = 2
        return renderer.cgImage.map { Image(decorative: $0, scale: 2) }
    }
}

#if os(macOS)
import AppKit

extension Snapshot {
    static func signOutAfterChatWindow(_ connection: Connection, _ scenes: Scenes) async {
        guard isInteractive, UserDefaults.standard.bool(forKey: "signOutAfterChatWindow") else { return }
        while scenes.chatWindows.isEmpty || NSApp.windows.filter(\.isVisible).count > 1, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(200)) }
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        connection.endFixtureSession()
    }

    func capture() async {
        NSApp.appearance = NSAppearance(named: UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" ? .darkAqua : .aqua)
        let height = UserDefaults.standard.double(forKey: "snapshotHeight")
        guard !Snapshot.isInteractive else {
            if height > 0, let window = NSApp.windows.first(where: \.isVisible) { window.setContentSize(NSSize(width: window.contentRect(forFrameRect: window.frame).width, height: height)) }
            return
        }
        if isSettings {
            try? await Task.sleep(for: .seconds(1))
            NSApp.windows.first { $0.identifier?.rawValue == "main" }?.orderOut(nil)
            try? await Task.sleep(for: .seconds(0.5))
        }
        guard let window = isSettings ? NSApp.windows.first(where: { $0.isVisible && $0.identifier?.rawValue.contains("Settings") == true }) : NSApp.windows.first(where: \.isVisible) else { exit(1) }
        window.isRestorable = false
        window.setFrameOrigin(NSPoint(x: -4000, y: 0))
        if self == .layoutInspector { window.setContentSize(NSSize(width: 860, height: 640)) }
        if self == .chatSelection { window.setContentSize(NSSize(width: 860, height: 900)) }
        if self == .chatTimestamps { window.setContentSize(NSSize(width: 560, height: 900)) }
        if [.chatWindow, .chatWindowMissing, .groupChat, .groupChatPaused, .groupChatContext, .groupChatRoutine, .groupWelcome].contains(self) { window.setContentSize(NSSize(width: 560, height: 640)) }
        if self == .readme { window.setContentSize(NSSize(width: 960, height: 780)) }
        if self == .chatWindowInspector { window.setContentSize(NSSize(width: 900, height: 640)) }
        if self == .sidebarCompact { window.setContentSize(NSSize(width: 760, height: 1000)) }
        if height > 0 { window.setContentSize(NSSize(width: window.contentRect(forFrameRect: window.frame).width, height: height)) }
        try? await Task.sleep(for: .seconds([.chatA2UICarousel, .chatA2UICarouselStates].contains(self) ? 6 : 1.5))
        if self == .chatSelection, let reply = window.contentView.map(replyTextViews)?.first(where: { $0.string.contains("Merino") }) {
            let text = reply.string as NSString
            let start = text.range(of: "Expect").location
            reply.setSelectedRange(NSRange(location: start, length: NSMaxRange(text.range(of: "Merino top")) - start))
            try? await Task.sleep(for: .seconds(0.5))
        }
        let sidebarWidth = UserDefaults.standard.double(forKey: "snapshotSidebarWidth")
        if self == .sidebarCompact || sidebarWidth > 0, let split = window.contentView.map(splitViews)?.last {
            for position in [330, sidebarWidth > 0 ? sidebarWidth : stripWidth] {
                split.setPosition(position, ofDividerAt: 0)
                try? await Task.sleep(for: .seconds(1))
            }
        }
        if UserDefaults.standard.bool(forKey: "measure") { await measure(window) }
        if let steps = UserDefaults.standard.string(forKey: "inspectorProbe") { await probeInspector(window, steps: steps.split(separator: ",")) }
        // cacheDisplay and ImageRenderer skip Liquid Glass; CGWindowListCreateImage is SDK-obsoleted but still exported for own windows.
        typealias CreateImage = @convention(c) (CGRect, CGWindowListOption, CGWindowID, CGWindowImageOption) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"),
              let image = unsafeBitCast(symbol, to: CreateImage.self)(.null, .optionIncludingWindow, CGWindowID((window.attachedSheet ?? window).windowNumber), [.boundsIgnoreFraming, .bestResolution])?.takeRetainedValue(),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { exit(1) }
        let output = URL.temporaryDirectory.appending(path: "\(rawValue).png")
        try? png.write(to: output)
        print(output.path(percentEncoded: false))
        exit(0)
    }

    private func splitViews(in view: NSView) -> [NSSplitView] {
        ((view as? NSSplitView).map { [$0] } ?? []) + view.subviews.flatMap(splitViews)
    }

    private func replyTextViews(in view: NSView) -> [ReplyTextView] {
        ((view as? ReplyTextView).map { [$0] } ?? []) + view.subviews.flatMap(replyTextViews)
    }

    private func probeInspector(_ window: NSWindow, steps: [Substring]) async {
        func splitControllers(_ view: NSView) -> [NSSplitViewController] {
            (((view as? NSSplitView)?.delegate as? NSSplitViewController).map { [$0] } ?? []) + view.subviews.flatMap(splitControllers)
        }
        let controllers = window.contentView.map(splitControllers) ?? []
        controllers.forEach { $0.splitView.autosaveName = nil }
        window.setFrameAutosaveName("")
        for step in steps {
            let value = Double(step.split(separator: ":").last ?? "") ?? 0
            if step == "open" || step == "close" { NotificationCenter.default.post(name: .measureInspector, object: step == "open") }
            if step.hasPrefix("sidebar:") { controllers.last?.splitView.setPosition(value, ofDividerAt: 0) }
            if step == "toggle" { controllers.last?.toggleSidebar(nil) }
            if step == "show", let view = window.toolbar?.items.last(where: { $0.label == "Show Sidebar" })?.view {
                let point = view.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1).map(window.sendEvent)
                }
            }
            if step.hasPrefix("width:") { window.setContentSize(NSSize(width: value > 0 ? value : window.contentMinSize.width, height: 640)) }
            try? await Task.sleep(for: .seconds(2))
            let columns = controllers.map { $0.splitViewItems.map { $0.isCollapsed ? "-" : "\(Int($0.viewController.view.frame.width))" }.joined(separator: "|") }
            print("PROBE \(step): window \(Int(window.contentLayoutRect.width)), min \(Int(window.contentMinSize.width)), columns \(columns)")
            fflush(stdout)
        }
        print("PROBE survived")
    }

    private func measure(_ window: NSWindow) async {
        func splitControllers(_ view: NSView) -> [NSSplitViewController] {
            (((view as? NSSplitView)?.delegate as? NSSplitViewController).map { [$0] } ?? []) + view.subviews.flatMap(splitControllers)
        }
        let controllers = window.contentView.map(splitControllers) ?? []
        controllers.forEach { $0.splitView.autosaveName = nil }
        window.setFrameAutosaveName("")
        func report(_ label: String) async {
            window.setContentSize(window.contentMinSize)
            try? await Task.sleep(for: .seconds(1))
            let columns = controllers.map { $0.splitViewItems.map { $0.isCollapsed ? "-" : "\(Int($0.viewController.view.frame.width))" }.joined(separator: "|") }
            let items = (window.toolbar?.items ?? []).compactMap { item in
                item.view.map { view in
                    let rect = view.convert(view.bounds, to: nil)
                    let hit = window.contentView?.superview?.hitTest(NSPoint(x: rect.midX, y: rect.midY))
                    return "\(item.label)@\(Int(rect.minX))\(hit?.isDescendant(of: view) == true ? "" : " (blocked)")"
                }
            }
            print("MEASURE \(rawValue) \(label): min \(Int(window.contentMinSize.width))x\(Int(window.contentMinSize.height)), max \(window.contentMaxSize.width > 10_000 ? "none" : "\(window.contentMaxSize)"), columns \(columns), toolbar \(items)")
        }
        await report("initial")
        NotificationCenter.default.post(name: .measureInspector, object: true)
        try? await Task.sleep(for: .seconds(1.5))
        await report("inspector open")
        controllers.last?.toggleSidebar(nil)
        try? await Task.sleep(for: .seconds(1.5))
        await report("inspector open, sidebar toggled")
        NotificationCenter.default.post(name: .measureInspector, object: false)
        try? await Task.sleep(for: .seconds(1.5))
        await report("inspector closed, sidebar toggled")
        window.setContentSize(NSSize(width: 4000, height: 3000))
        try? await Task.sleep(for: .seconds(1))
        print("MEASURE \(rawValue) largest \(Int(window.contentLayoutRect.width))x\(Int(window.contentLayoutRect.height))")
        exit(0)
    }
}

extension Notification.Name {
    static let measureInspector = Notification.Name("measureInspector")
}
#else
extension Snapshot {
    func capture() async {
        try? await Task.sleep(for: .seconds([.chatA2UICarousel, .chatA2UICarouselStates].contains(self) ? 6 : 1.5))
        print("ready")
        fflush(stdout)
    }
}
#endif
