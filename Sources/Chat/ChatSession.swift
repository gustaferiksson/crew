import Foundation
import Observation

@Observable
final class ChatSession: AttachmentSource {
    private(set) var transcript = Transcript() {
        didSet { refreshVisible() }
    }
    private(set) var busySince: Date? {
        didSet { refreshVisible() }
    }
    private(set) var subagents: [Subagent] = [] {
        didSet { refreshVisible() }
    }
    private(set) var supportsSubagents = true
    private(set) var showsSeed: Bool
    private(set) var visible = Transcript()
    private(set) var openRequests: [ServerRequest] = [] {
        didSet { payments = payments.filter { payment in openRequests.contains { $0.id == payment.key } } }
    }
    private(set) var payments: [ServerRequest.ID: PaymentCardState] = [:]
    private(set) var endedPayment: String?
    private(set) var todos: [TodoItem] = []
    var returned: [String] = []
    var dismissedOffer: Turn.ID?
    private(set) var seenFailure: Turn.ID?
    private(set) var generatingTool: String?
    private(set) var statusLine: String?
    private(set) var failure: String?
    private(set) var slashCommands: [SlashCommand] = []
    private(set) var earlier = EarlierHistory.complete
    private(set) var context: ContextUsage?
    private(set) var mcpServers: Set<String> = []
    private var serversLoad: Task<Void, Never>?

    let profile: String
    private let title: String
    private let gateway: Gateway
    private let urlSession: URLSession
    private var stored: StoredSessionID?
    private(set) var runtime: RuntimeSessionID?
    private var epoch: String?
    private var appliedSeq = 0
    private var todoRevision = -1
    private var awaitedPayment: String?
    private var syncedPosition: ReadPosition?
    private var serverPosition: ReadPosition?
    private var isSyncing = false
    private var subagentEvents = 0
    private var coveredByOwnTurn = false
    private var attachFailed = false
    private var pages = HistoryPages()
    private var pagedSession: StoredSessionID?

    init(bot: Bot, resuming session: StoredSessionID? = nil, seed: Transcript = Transcript(), gateway: Gateway, urlSession: URLSession) {
        self.transcript = seed
        self.visible = seed.visible
        self.showsSeed = !seed.turns.isEmpty
        self.profile = bot.name
        self.title = bot.title
        self.stored = session ?? bot.canonicalSession?.id
        self.syncedPosition = session == nil ? bot.canonicalSession?.position : nil
        self.gateway = gateway
        self.urlSession = urlSession
    }

    convenience init(fixture bot: Bot, transcript: Transcript, todos: [TodoItem], urlSession: URLSession = .shared, requests: [ServerRequest] = [], payments: [ServerRequest.ID: PaymentCardState] = [:], context: ContextUsage? = nil, runtime: RuntimeSessionID? = nil, mcpServers: Set<String> = [], server: URL = URL(filePath: "/")) {
        self.init(bot: bot, gateway: Gateway(server: server, urlSession: urlSession) { throw CancellationError() }, urlSession: urlSession)
        self.runtime = runtime
        self.transcript = transcript
        self.context = context
        self.todos = todos
        self.openRequests = requests
        self.payments = payments
        self.mcpServers = mcpServers
    }

    var request: PendingRequest? {
        let pending = openRequests.compactMap(PendingRequest.init).map { $0.showingSend(in: mcpServers) }
        return pending.first(where: \.isPayment) ?? pending.first
    }

    var isRunning: Bool {
        transcript.turns.last?.status == .streaming
    }

    func run() async {
        let events = gateway.events()
        let requests = gateway.serverRequests()
        await withDiscardingTaskGroup { group in
            group.addTask {
                for await request in requests { await self.receive(request) }
            }
            group.addTask {
                if await self.gateway.status == .connected { await self.attach() }
                for await event in events { await self.handle(event) }
            }
        }
    }

    private func refreshVisible() {
        visible = transcript.visible
        guard !isRunning else { return }
        if let busySince {
            visible.turns.append(Turn(id: Turn.busyElsewhereID, status: .streaming, startedAt: busySince))
        } else if let since = subagents.map(\.startedAt).min() {
            let work = subagents.map { WorkItem(id: $0.id, kind: .note($0.goal), startedAt: $0.startedAt) }
            visible.turns.append(Turn(id: Turn.subagentsID, work: work, status: .streaming, startedAt: since))
        }
    }

    func watchSubagents() async {
        while supportsSubagents, !Task.isCancelled {
            await refreshSubagents()
            try? await Task.sleep(for: .seconds(5))
        }
    }

    private func refreshSubagents() async {
        guard let runtime else { return }
        let seen = subagentEvents
        do {
            let list = try await gateway.call("subagent.list", ["session_id": runtime.rawValue, "profile": profile], as: SubagentList.self)
            guard seen == subagentEvents, runtime == self.runtime else { return }
            let live = list.subagents.filter(\.isTopLevel)
            if live != subagents { subagents = live }
        } catch GatewayError.rpc(let code, let message) where code == -32601 || message.lowercased().contains("method not found") {
            supportsSubagents = false
        } catch {}
    }

    func update(busy: Bool) {
        if isRunning {
            coveredByOwnTurn = busy
        } else if !busy {
            coveredByOwnTurn = false
        }
        let elsewhere = busy && !isRunning && !coveredByOwnTurn
        guard elsewhere != (busySince != nil) else { return }
        busySince = elsewhere ? .now : nil
        if !elsewhere { submitQueued() }
    }

    func sync(to position: ReadPosition?) {
        serverPosition = position
        guard !isSyncing else { return }
        isSyncing = true
        Task {
            while let position = serverPosition, position != syncedPosition, !isRunning {
                syncedPosition = position
                let shown = transcript
                let session = StoredSessionID(rawValue: position.session)
                guard let rows = try? await history(of: session, profile: profile, on: gateway.server, with: urlSession, limit: BotStore.pageRows),
                      var reloaded = try? await merge(latest: rows, of: session)
                else {
                    syncedPosition = nil
                    break
                }
                guard transcript == shown else {
                    syncedPosition = nil
                    continue
                }
                reloaded.keepCommands(from: shown)
                reloaded.adoptIDs(from: shown)
                reloaded.keepFailures(from: shown)
                reloaded.waiting = shown.waiting
                transcript = reloaded
                showsSeed = false
            }
            isSyncing = false
        }
    }

    func send(_ text: String, attachments: [Attachment] = [], mentioning bots: [Bot] = [], mode: SendMode) {
        let prompt = Prompt(text: text.trimmingCharacters(in: .whitespacesAndNewlines), sentAt: .now, attachments: attachments, mentionNote: mentionNote(for: bots))
        guard !prompt.text.isEmpty || !attachments.isEmpty else { return }
        guard let runtime else {
            transcript.wait(prompt, as: .queued)
            guard attachFailed else { return }
            Task { await attach() }
            return
        }
        guard !isRunning else { return sendWhileRunning(prompt, mode: mode, runtime: runtime) }
        guard busySince == nil else { return transcript.wait(prompt, as: .queued) }
        submit(prompt)
    }

    private func sendWhileRunning(_ prompt: Prompt, mode: SendMode, runtime: RuntimeSessionID) {
        if mode == .queue || prompt.attachments.isEmpty && slashInvocation(prompt.text, in: slashCommands) != nil || !prompt.attachments.isEmpty || transcript.turns.last.map({ $0.agentMessage != nil || $0.delivery != nil }) == true { return transcript.wait(prompt, as: .queued) }
        let id = UUID().uuidString
        transcript.wait(prompt, as: .steer, id: id)
        Task {
            do {
                try await gateway.control("session.steer", on: runtime, profile: profile, ["text": .string(prompt.text)])
            } catch {
                returned += transcript.dropWaiting { $0.id == id }
                failure = error.localizedDescription
            }
        }
    }

    static let ownerBusyCode = 4090
    static let ownerBusyPrefix = "The gateway is running a turn in this chat"

    func react(_ emoji: String?, on side: ReactionSide, in id: Turn.ID) {
        guard let runtime, let index = transcript.turns.firstIndex(where: { $0.id == id }) else { return }
        let turn = transcript.turns[index]
        let row = side == .prompt ? turn.promptRow : turn.replyRow
        guard row != nil || index == transcript.turns.count - 1 else { return }

        let before = (side == .prompt ? turn.promptReactions : turn.replyReactions) ?? []
        let mine = emoji.map { [Reaction(emoji: $0, author: "user")] } ?? []
        transcript.setReactions(before.filter { $0.author != "user" } + mine, on: side, row: nil, in: id)
        let target: [String: JSONValue] = row.map { ["row_id": .number(Double($0))] } ?? ["newest_role": .string(side == .prompt ? "user" : "assistant")]
        let params = target.merging(["session_id": .string(runtime.rawValue), "profile": .string(profile), "emoji": emoji.map(JSONValue.string) ?? .null, "author": .string("user")]) { $1 }
        Task {
            do {
                let reply = try await gateway.call("message.react", params, as: ReactReply.self)
                transcript.setReactions(reply.reactions, on: side, row: reply.rowID, in: id)
            } catch {
                transcript.setReactions(before, on: side, row: nil, in: id)
                failure = error.localizedDescription
            }
        }
    }

    func unqueue(_ id: Turn.ID) {
        returned += transcript.dropWaiting { $0.id == id }
    }

    func sendHidden(_ text: String) {
        guard let runtime else { return failure = String(localized: "Not connected yet. Try again in a moment.") }
        guard !isRunning else { return }
        transcript.begin(remote: text, displayKind: "hidden", at: .now)
        Task {
            do {
                _ = try await gateway.call("prompt.submit", ["submission_id": UUID().uuidString.lowercased(), "session_id": runtime.rawValue, "profile": profile, "text": text, "display_kind": "hidden"], as: JSONValue.self)
            } catch {
                transcript.apply(.messageComplete(text: "", status: .error, error: error.localizedDescription))
            }
        }
    }

    func stop() {
        guard let runtime else { return }
        returned += transcript.dropWaiting { $0.pending != .taken }
        Task {
            do {
                try await gateway.control("session.interrupt", on: runtime, profile: profile)
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    var canManage: Bool {
        runtime != nil && !isRunning && !transcript.turns.isEmpty
    }

    // After a compaction session.usage omits the context fields until the next turn; the breakdown re-estimates at once.
    static let compactedContextMethod = "session.context_breakdown"

    func compact() async throws -> String? {
        guard let runtime, let stored, !isRunning else { return nil }
        let reply = try await gateway.mutate("compress", on: runtime, profile: profile, as: CompressReply.self, timeout: .seconds(300))
        let shown = transcript
        pagedSession = nil
        var reloaded = try await merge(latest: try await history(of: stored, profile: profile, on: gateway.server, with: urlSession, limit: BotStore.pageRows), of: stored)
        reloaded.keepCommands(from: shown)
        reloaded.adoptIDs(from: shown)
        transcript = reloaded
        context = (try? await gateway.call(Self.compactedContextMethod, ["session_id": runtime.rawValue, "profile": profile], as: ContextUsage.self)) ?? context
        return reply.summary?.headline
    }

    func startNewChat() async throws {
        guard let runtime, stored != nil, !isRunning else { return }
        Speaker.shared.stop()
        for (operation, payload) in botChatRetirement() {
            _ = try await gateway.mutate(operation, payload, on: runtime, profile: profile, as: JSONValue.self)
        }
        stored = nil
        self.runtime = nil
        context = nil
        let waiting = transcript.waiting
        transcript = Transcript()
        transcript.waiting = waiting
        pagedSession = nil
        earlier = .complete
        openRequests = []
        todos = []
        failure = nil
        await attach()
        if let failure { throw GatewayError.rpc(code: 0, message: failure) }
    }

    func contextBreakdown() async throws -> [ContextCategory] {
        guard let runtime else { return [] }
        return try await gateway.call("session.context_breakdown", ["session_id": runtime.rawValue, "profile": profile], as: ContextBreakdown.self).categories
    }

    func respond(to id: ApprovalRequest.ID, with choice: ApprovalChoice, reason: String? = nil) {
        let approve: (Gateway, RuntimeSessionID, String) async throws -> Void = { _ = try await $0.respondToApproval(id, with: choice.rawValue, in: $1, profile: $2) }
        guard let request = openRequests.first(where: { $0.id == id }), case .approval(let approval) = PendingRequest(request), approval.isPayment else {
            return answer(id, srq: ApprovalAnswer(choice, reason: reason), prompt: approve)
        }
        guard choice == .deny || choice == .once else { return }
        guard let runtime, let requestID = approval.requestID else {
            return choice == .deny ? answer(id, srq: ["choice": choice.rawValue], prompt: approve) : ()
        }
        if choice == .deny {
            openRequests.removeAll { $0.id == id }
        } else {
            payments[id]?.isApproved = true
        }
        payments[id]?.failure = nil
        Task {
            do {
                let reply = try await gateway.respondToApproval(requestID, with: choice.rawValue, in: runtime, profile: profile)
                if choice == .once, reply.status == "already_resolved" {
                    let details = try? await paymentsCall("payments/requests/\(requestID)", on: gateway.server, with: urlSession, as: PaymentDetails.self)
                    if details?.state != .approved { payments[id]?.isApproved = false }
                }
                if choice == .once, payments[id]?.isApproved == true { try? await Task.sleep(for: .seconds(0.8)) }
                openRequests.removeAll { $0.id == id }
            } catch GatewayError.rpc(code: 4001, _) {
                openRequests.removeAll { $0.id == id }
            } catch {
                if !openRequests.contains(where: { $0.id == id }) { openRequests.insert(request, at: 0) }
                payments[id, default: PaymentCardState()].isApproved = false
                payments[id]?.failure = String(localized: "Couldn't reach Hermes. Try again.")
                if payments[id]?.lookup == .loading { lookUp(request) }
            }
        }
    }

    func retryPayment(_ id: ApprovalRequest.ID) {
        guard let request = openRequests.first(where: { $0.id == id }) else { return }
        lookUp(request)
    }

    func expirePayment(_ id: ApprovalRequest.ID) {
        openRequests.removeAll { $0.id == id }
    }

    func expectPayment(_ requestID: String) {
        awaitedPayment = requestID
        endedPayment = nil
        guard runtime != nil else { return }
        Task { await checkAwaitedPayment() }
    }

    func markFailureSeen() {
        guard let last = transcript.turns.last, last.status == .error else { return }
        seenFailure = last.id
    }

    func dismissEndedPayment() {
        endedPayment = nil
    }

    private func lookUp(_ request: ServerRequest) {
        guard case .approval(let approval) = PendingRequest(request) else { return }
        payments[request.id, default: PaymentCardState()].lookup = .loading
        Task {
            let lookup = await lookUpPayment(approval, on: gateway.server, with: urlSession)
            guard openRequests.contains(where: { $0.id == request.id }) else { return }
            payments[request.id, default: PaymentCardState()].lookup = lookup
        }
    }

    private func checkAwaitedPayment() async {
        guard let requestID = awaitedPayment else { return }
        awaitedPayment = nil
        let isOpen = openRequests.contains { request in
            guard case .approval(let approval) = PendingRequest(request) else { return false }
            return approval.requestID == requestID
        }
        guard !isOpen, let details = try? await paymentsCall("payments/requests/\(requestID)", on: gateway.server, with: urlSession, as: PaymentDetails.self) else { return }
        endedPayment = endedPaymentNotice(details)
    }

    func answer(_ id: QuestionRequest.ID, with answers: [String: String]) {
        answer(id, srq: answers.isEmpty ? [:] : ["answers": answers]) { try await $0.respondToClarify(id, with: answers.values.first ?? "", in: $1, profile: $2) }
    }

    private func answer(_ id: String, srq result: some Encodable & Sendable, prompt send: @escaping (Gateway, RuntimeSessionID, String) async throws -> Void) {
        guard let request = openRequests.first(where: { $0.id == id }) else { return }
        openRequests.removeAll { $0.id == id }
        Task {
            do {
                if id.hasPrefix("srq-") {
                    try await gateway.reply(to: request, with: result)
                } else if let runtime {
                    try await send(gateway, runtime, profile)
                }
            } catch let error as GatewayError where error.endsPrompt {
                return
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    func download(_ attachment: Attachment) async throws -> Data {
        if let data = attachment.data { return data }
        guard let path = attachment.path else { throw HermesError.invalidResponse }
        var request = hermesRequest("api/fs/download", on: gateway.server)
        request.url?.append(queryItems: [
            URLQueryItem(name: "path", value: path),
            URLQueryItem(name: "profile", value: profile),
        ] + (stored.map { [URLQueryItem(name: "session_id", value: $0.rawValue)] } ?? []))
        let (data, response) = try await urlSession.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) else {
            throw HermesError.server((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return data
    }

    func completePath(_ word: String) async -> [PathCompletion] {
        guard let runtime else { return [] }
        return (try? await gateway.call("complete.path", ["session_id": runtime.rawValue, "profile": profile, "word": word], as: PathCompletions.self).items) ?? []
    }

    private func submit(_ prompt: Prompt) {
        guard let runtime else { return }
        if prompt.attachments.isEmpty, prompt.payload == nil, let (command, arg) = slashInvocation(prompt.text, in: slashCommands) {
            return run(command, arg: arg, line: prompt.text, on: runtime)
        }
        let id = UUID().uuidString
        transcript.begin(prompt: prompt.text, attachments: prompt.attachments, id: id)
        Task {
            do {
                try await submitPrompt(prompt.payload ?? prompt.text + prompt.mentionNote, attachments: prompt.attachments, in: runtime, profile: profile, via: gateway)
            } catch GatewayError.rpc(Self.ownerBusyCode, let message) where message.hasPrefix(Self.ownerBusyPrefix) {
                transcript.requeue(prompt, replacing: id)
                busySince = .now
            } catch {
                transcript.apply(.messageComplete(text: "", status: .error, error: error.localizedDescription))
            }
        }
    }

    private func run(_ command: SlashCommand, arg: String, line: String, on runtime: RuntimeSessionID) {
        let id = UUID().uuidString
        if !command.isSkill { transcript.beginCommand(line, id: id) }
        Task {
            do {
                if command.isSkill {
                    let reply = try await gateway.call("command.dispatch", ["session_id": runtime.rawValue, "profile": profile, "name": String(command.name.dropFirst()), "arg": arg], as: SlashReply.self)
                    return try await perform(reply, command: id)
                }
                if command.name == "/compress" {
                    transcript.finishCommand(id, output: nil, notice: try await compact())
                    return submitQueued()
                }
                if command.name == "/new" { return try await startNewChat() }
                if command.name == "/reload" { return try await reload(arg, command: id, on: runtime) }
                let reply = try await gateway.call("slash.exec", ["session_id": runtime.rawValue, "profile": profile, "command": line], as: SlashReply.self)
                try await reload()
                try await perform(reply, command: id)
            } catch {
                let message = if case GatewayError.rpc(_, let message) = error { message } else { error.localizedDescription }
                if !transcript.turns.contains(where: { $0.id == id }) { transcript.beginCommand(line, id: id) }
                transcript.finishCommand(id, output: nil, failure: message)
                submitQueued()
            }
        }
    }

    private func reload(_ arg: String, command id: String, on runtime: RuntimeSessionID) async throws {
        let words = arg.lowercased().split(separator: " ")
        let session = ["session_id": JSONValue.string(runtime.rawValue), "profile": .string(profile)]
        if words.first == "mcp" {
            transcript.finishCommand(id, output: try await reloadMCP(on: runtime))
        } else if words.first == "skills" {
            let reply = try await gateway.call("skills.reload", session, as: SlashReply.self)
            transcript.finishCommand(id, output: reply.output)
        } else {
            transcript.finishCommand(id, output: nil, failure: "usage: /reload [mcp|skills]")
        }
        submitQueued()
    }

    func reloadMCP() async throws -> String {
        guard let runtime else { throw GatewayError.notConnected }
        return try await reloadMCP(on: runtime)
    }

    private func reloadMCP(on runtime: RuntimeSessionID) async throws -> String {
        let reply = try await gateway.call("reload.mcp", ["session_id": JSONValue.string(runtime.rawValue), "profile": .string(profile), "confirm": .bool(true)], as: MCPReload.self)
        return reply.summary(for: title)
    }

    private func perform(_ reply: SlashReply, command id: String) async throws {
        if reply.type == "alias", let target = reply.target, let runtime {
            let aliased = try await gateway.call("slash.exec", ["session_id": runtime.rawValue, "profile": profile, "command": "/\(target)"], as: SlashReply.self)
            return try await perform(aliased, command: id)
        }
        let sends = reply.type == "send" || reply.type == "skill"
        if sends || reply.type == "prefill" {
            transcript.finishCommand(id, output: nil, notice: reply.notice)
        } else {
            transcript.finishCommand(id, output: [reply.warning, reply.output].compactMap(\.self).joined(separator: "\n"))
        }
        if reply.type == "prefill", let message = reply.message { returned.append(Prompt(raw: message, sentAt: .now).text) }
        guard sends, let message = reply.message, !message.isEmpty else { return submitQueued() }
        let prompt = Prompt(text: reply.display ?? Prompt(raw: message, sentAt: .now).text, sentAt: .now, payload: message)
        guard isRunning else { return submit(prompt) }
        transcript.wait(prompt, as: .queued)
    }

    private func submitQueued() {
        guard !isRunning, let next = transcript.dequeue() else { return }
        submit(next)
    }

    private func reload() async throws {
        guard let stored else { return }
        try await load(gateway.call("session.resume", ResumeParams(sessionID: stored, profile: profile), as: LiveSnapshot.self))
    }

    func seed(_ seed: Transcript) {
        guard runtime == nil, transcript.turns.isEmpty, transcript.waiting.isEmpty, !seed.turns.isEmpty else { return }
        transcript = seed
        showsSeed = true
    }

    func attach() async {
        attachFailed = false
        do {
            let (stored, snapshot) = try await openBotChat(stored, profile: profile, via: gateway)
            self.stored = stored
            let catalog = Task { [gateway, profile] in try? await gateway.call("commands.catalog", ["profile": profile], as: SlashCatalog.self).commands }
            if transcript.waiting.contains(where: { $0.prompt?.text.hasPrefix("/") == true }) { slashCommands = await catalog.value ?? slashCommands }
            try await load(snapshot)
            slashCommands = await catalog.value ?? slashCommands
        } catch {
            failure = error.localizedDescription
            attachFailed = runtime == nil
            let isOffline = error is URLError || error as? GatewayError == .notConnected || error as? GatewayError == .disconnected || error as? GatewayError == .timedOut
            if runtime == nil, !isOffline { returned += transcript.dropWaiting { $0.pending == .queued && $0.prompt?.attachments.isEmpty != false } }
        }
    }

    private func reattach(epoch newEpoch: String?) async {
        guard let runtime, let stored, newEpoch == epoch else { return await attach() }
        do {
            let snapshot = try await gateway.call("session.resume", ResumeParams(sessionID: stored, profile: profile), as: LiveSnapshot.self)
            let replay = snapshot.sessionID == runtime ? try await gateway.eventsSince(runtime, profile: profile, after: appliedSeq) : nil
            guard let replay, !replay.truncated, !replay.events.contains(where: { $0.type == "message.start" }) else { return try await load(snapshot) }
            for event in replay.events { apply(event) }
            if isRunning, snapshot.running != true { return try await load(snapshot) }
            for request in snapshot.requests + replay.openRequests { await receive(request) }
        } catch {
            failure = error.localizedDescription
        }
    }

    private func load(_ snapshot: LiveSnapshot) async throws {
        let stored = snapshot.storedSessionID ?? stored
        let rows = if let stored, snapshot.messageCount != 0 {
            try await history(of: stored, profile: profile, on: gateway.server, with: urlSession, limit: BotStore.pageRows)
        } else {
            [HistoryRow]()
        }
        let replay = try await gateway.eventsSince(snapshot.sessionID, profile: profile, after: 0)
        var transcript = try await merge(latest: rows, of: stored)
        transcript.keepCommands(from: self.transcript)
        if snapshot.running == true {
            let startedAt = snapshot.turnStartedAt.map(Date.init(timeIntervalSince1970:)) ?? .now
            let user = snapshot.inflight?.user ?? ""
            if !user.isEmpty, transcript.turns.last?.prompt?.text == Prompt(raw: user, sentAt: startedAt).text { transcript.turns.removeLast() }
            transcript.begin(remote: user, displayKind: snapshot.inflight?.displayKind, at: startedAt)
        }
        let previous = self.transcript
        transcript.waiting = previous.waiting.filter { waiting in
            guard waiting.pending != .queued else { return true }
            let text = waiting.prompt?.text ?? ""
            return snapshot.running == true && !transcript.turns.contains { $0.startedAt >= waiting.startedAt.addingTimeInterval(-1) && $0.prompt?.text.contains(text) == true }
        }
        self.stored = stored
        self.transcript = transcript
        showsSeed = false
        runtime = snapshot.sessionID
        context = snapshot.info?.usage ?? context
        epoch = replay.epoch
        appliedSeq = 0
        todos = snapshot.todoState?.todos ?? []
        todoRevision = snapshot.todoState?.revision ?? -1
        generatingTool = nil
        statusLine = nil
        failure = nil
        if snapshot.running == true {
            if let start = replay.events.lastIndex(where: { $0.type == "message.start" }) {
                for event in replay.events[start...] { apply(event) }
            } else {
                self.transcript.apply(.messageDelta(snapshot.inflight?.assistant ?? ""))
                for event in replay.events where event.type == "message.complete" { apply(event) }
            }
        }
        self.transcript.adoptIDs(from: previous)
        if !isRunning, let next = self.transcript.dequeue() { submit(next) }
        appliedSeq = max(appliedSeq, replay.latestSeq)
        let incoming = snapshot.requests + replay.openRequests
        openRequests.removeAll { request in request.sessionID != snapshot.sessionID || !incoming.contains { $0.id == request.id } }
        for request in incoming { await receive(request) }
        await checkAwaitedPayment()
        await refreshSubagents()
    }

    func loadEarlier() {
        guard earlier == .more || earlier == .failed, let session = pagedSession else { return }
        earlier = .loading
        Task {
            var older: Transcript
            repeat {
                let oldest = pages.rows.first?.id
                guard let rows = try? await history(of: session, profile: profile, on: gateway.server, with: urlSession, limit: BotStore.pageRows, offset: pages.rows.count) else {
                    if pagedSession == session { earlier = .failed }
                    return
                }
                guard pagedSession == session, pages.rows.first?.id == oldest else { return }
                let held = pages.rows.count
                pages.prepend(older: rows)
                older = pages.transcript
                if pages.rows.count == held { break }
            } while !pages.reachedStart && older.turns.first.map { first in transcript.turns.contains { $0.id == first.id } } != false
            let shown = Set(transcript.turns.map(\.id))
            transcript.turns.insert(contentsOf: older.turns.prefix { !shown.contains($0.id) }, at: 0)
            earlier = pages.reachedStart ? .complete : .more
        }
    }

    private func merge(latest rows: [HistoryRow], of session: StoredSessionID?) async throws -> Transcript {
        if pagedSession != session { pages = HistoryPages() }
        pagedSession = session
        pages.merge(latest: rows)
        var merged = pages.transcript
        while let session, merged.turns.isEmpty, !pages.reachedStart {
            let held = pages.rows.count
            pages.prepend(older: try await history(of: session, profile: profile, on: gateway.server, with: urlSession, limit: BotStore.pageRows, offset: held))
            merged = pages.transcript
            if pages.rows.count == held { break }
        }
        earlier = pages.reachedStart ? .complete : .more
        return merged
    }

    func receive(_ request: ServerRequest) async {
        guard PendingRequest(request) != nil else {
            guard let runtime, request.sessionID == runtime, !openRequests.contains(where: { $0.id == request.id }) else { return }
            try? await gateway.decline(request, code: 4404, message: "Crew can't show this request.")
            return
        }
        open(request)
    }

    private func open(_ request: ServerRequest) {
        guard let runtime, request.sessionID == runtime else { return }
        if let held = openRequests.firstIndex(where: { $0.id == request.id }) {
            if let endsAt = request.endsAt { openRequests[held].endsAt = endsAt }
            return
        }
        openRequests.append(request)
        if PendingRequest(request)?.isPayment == true { lookUp(request) }
        guard case .approval(let approval) = PendingRequest(request), let target = SendApproval.target(of: approval.command), !mcpServers.contains(target.server) else { return }
        serversLoad = serversLoad ?? Task { [weak self] in
            await self?.loadMCPServers()
            self?.serversLoad = nil
        }
    }

    func loadMCPServers() async {
        guard let list = try? await fetch(mcpRequest("servers", profile: profile, on: gateway.server), with: urlSession, as: MCPServerList.self) else { return }
        mcpServers = Set(list.servers.map(\.name))
    }

    private func handle(_ event: GatewayEvent) async {
        if event.type == "gateway.ready" {
            let epoch: String? = if case .object(let payload) = event.payload, case .string(let value) = payload["replay_epoch"] { value } else { nil }
            return await reattach(epoch: epoch)
        }
        guard let runtime, event.sessionID == runtime else { return }
        await ingest(event)
    }

    private func ingest(_ event: GatewayEvent) async {
        guard event.type == "message.start", !isRunning, let runtime, let seq = event.seq, seq > appliedSeq else { return apply(event) }
        let snapshot = try? await gateway.call("session.resume", ReattachParams(sessionID: runtime, profile: profile), as: LiveSnapshot.self)
        guard !isRunning, runtime == self.runtime, seq > appliedSeq else { return apply(event) }
        appliedSeq = seq
        statusLine = nil
        let startedAt = snapshot?.turnStartedAt.map(Date.init(timeIntervalSince1970:)) ?? .now
        transcript.begin(remote: snapshot?.inflight?.user ?? "", displayKind: snapshot?.inflight?.displayKind, at: startedAt)
    }

    func apply(_ event: GatewayEvent) {
        if let seq = event.seq {
            guard seq > appliedSeq else { return }
            appliedSeq = seq
        }
        if event.type == "message.reaction" {
            guard let data = try? JSONEncoder().encode(event.payload), let update = try? JSONDecoder().decode(ReactReply.self, from: data) else { return }
            return transcript.setReactions(update.reactions, row: update.rowID)
        }
        let payload = (try? JSONDecoder().decode(EventPayload.self, from: JSONEncoder().encode(event.payload))) ?? EventPayload()
        if let todos = payload.todos, payload.revision ?? .max >= todoRevision {
            self.todos = todos
            todoRevision = payload.revision ?? todoRevision
        }
        if let usage = payload.usage { context = usage }
        let type = event.type
        if type == "subagent.start" || type == "subagent.complete" {
            guard let data = try? JSONEncoder().encode(event.payload), let child = try? JSONDecoder().decode(Subagent.self, from: data), child.isTopLevel else { return }
            subagentEvents += 1
            subagents.removeAll { $0.id == child.id }
            if type == "subagent.start" { subagents.append(child) }
            return
        }
        if type == "message.start" {
            statusLine = nil
            return transcript.apply(.messageStart)
        }
        if type == "thinking.delta" { return transcript.takeSteers() }
        if type == "message.delta" { return transcript.apply(.messageDelta(payload.text ?? "")) }
        if type == "reasoning.delta" { return transcript.apply(.reasoningDelta(payload.text ?? "")) }
        if type == "reasoning.available" { return transcript.apply(.reasoningAvailable(payload.text ?? "")) }
        if type == "message.interim" { return transcript.apply(.interim(payload.text ?? "")) }
        if type == "status.update" {
            let first = payload.text?.unicodeScalars.first
            // Hermes prefixes its informational diagnostics with ℹ (U+2139) and its warnings with ⚠ (U+26A0).
            guard first != "\u{2139}" else { return }
            let kind = if case .object(let object) = event.payload { object["kind"] } else { JSONValue?.none }
            guard kind != .string("warn"), first != "\u{26A0}" else { return transcript.warn(payload.text ?? "") }
            let text = payload.text
            let leadsWithEmoji = text?.first.map { $0.unicodeScalars.first?.properties.isEmojiPresentation == true || $0.unicodeScalars.contains("\u{FE0F}") } == true
            statusLine = leadsWithEmoji ? text?.dropFirst().drop(while: \.isWhitespace).description : text
            return
        }
        if type == "tool.generating" {
            generatingTool = payload.name
            return
        }
        if type == "tool.start", let id = payload.toolID {
            generatingTool = nil
            return transcript.apply(.toolStart(id: id, name: payload.name ?? "tool", context: payload.context, arguments: payload.arguments ?? ""))
        }
        if type == "tool.progress", let id = payload.toolID {
            return transcript.apply(.toolProgress(id: id, percent: payload.percent, message: payload.message))
        }
        if type == "tool.complete", let id = payload.toolID {
            let isVault = transcript.turns.last?.work.contains { item in
                guard item.id == id, case .tool(let call) = item.kind else { return false }
                return call.name == "browser_vault"
            } ?? false
            if isVault { openRequests.removeAll { PendingRequest($0)?.isPayment == true } }
            return transcript.apply(.toolComplete(id: id, duration: payload.duration, summary: payload.summary, result: payload.result ?? "", imagePath: payload.imagePath))
        }
        if type == "message.complete" {
            let hasThinking = transcript.turns.last?.work.contains { if case .thinking = $0.kind { true } else { false } } ?? false
            if let reasoning = payload.reasoning, !reasoning.isEmpty, !hasThinking {
                transcript.apply(.reasoningAvailable(reasoning))
            }
            let status = payload.status.flatMap(Turn.Status.init(rawValue:)) ?? .complete
            let limit = LimitFailure(payload.errorSurface)
            transcript.apply(.messageComplete(text: limit != nil && payload.partial != true ? "" : payload.text ?? "", status: status, error: payload.error ?? payload.failureReason, limit: limit))
            openRequests.removeAll { PendingRequest($0)?.isPayment == true }
            generatingTool = nil
            statusLine = nil
            sync(to: serverPosition)
            if status != .complete { returned += transcript.dropWaiting { $0.pending == .steer } }
            guard let next = transcript.dequeue() else { return }
            return submit(next)
        }
        if type == "error" {
            failure = payload.message
            guard isRunning else { return }
            return transcript.apply(.messageComplete(text: "", status: .error, error: payload.message))
        }
        if type == "approval.request" || type == "clarify.request" {
            guard let runtime, let request = ServerRequest(liveEvent: event.payload, in: runtime) else { return }
            return open(request)
        }
        if type == "approval.settled" || type == "clarify.settled" {
            guard case .object(let fields) = event.payload, case .string(let id) = fields["prompt_id"] else { return }
            openRequests.removeAll { $0.id == id }
            return
        }
        if type == "request.cancel" {
            openRequests.removeAll { $0.id == payload.id }
            return
        }
        if type == "approval.cancelled" {
            let cancelled = payload.requestIDs ?? []
            openRequests.removeAll { request in
                guard case .object(let params) = request.params, case .string(let id) = params["request_id"] else { return false }
                return cancelled.contains(id)
            }
        }
    }
}

extension PendingRequest {
    nonisolated init?(_ request: ServerRequest) {
        guard let data = try? JSONEncoder().encode(request.params) else { return nil }
        if request.method == "approval", let params = try? JSONDecoder().decode(ApprovalParams.self, from: data) {
            var approval = ApprovalRequest(id: request.id, params: params)
            approval.endsAt = request.endsAt
            self = .approval(approval)
            return
        }
        if request.method == "clarify", let params = try? JSONDecoder().decode(ClarifyParams.self, from: data) {
            self = .question(QuestionRequest(id: request.id, questions: params.questions.map {
                QuestionRequest.Question(id: $0.qid, text: $0.question, choices: $0.choices ?? [], isMultiSelect: $0.multiSelect ?? false)
            }, endsAt: request.endsAt))
            return
        }
        return nil
    }
}

nonisolated struct ApprovalParams: Decodable, Sendable {
    let command: String?
    let description: String?
    let choices: [String]?
    let toolName: String?
    let requestID: String?
    let kind: String?
    let path: String?
    let access: String?
    let host: String?
    let label: String?
    let risk: String?

    private enum CodingKeys: String, CodingKey {
        case command, description, choices, kind, path, access, host, label, risk
        case toolName = "tool_name"
        case requestID = "request_id"
    }

    var subject: ApprovalSubject {
        let command = (command ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let path = (path ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let host = (host ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let label = (label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == "access", !path.isEmpty {
            return .folder(path: path, readWrite: access.map { $0 == "read_write" })
        }
        if kind == "network", !host.isEmpty { return .site(name: label.isEmpty ? host : label, host: label.isEmpty ? nil : host) }
        if (kind == nil || kind == "command" || kind == "approval"), !command.isEmpty { return .command }
        return .other
    }
}

extension ApprovalRequest {
    nonisolated init(id: String, params: ApprovalParams, requester: String? = nil) {
        let risk = params.risk?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(
            id: id,
            command: params.command ?? "",
            description: params.description ?? "",
            toolName: params.toolName,
            choices: (params.choices ?? []).compactMap(ApprovalChoice.init(rawValue:)),
            requester: requester,
            requestID: params.requestID,
            subject: params.subject,
            risk: risk?.isEmpty == false ? risk : nil
        )
    }
}

nonisolated struct ApprovalRespondReply: Decodable, Sendable {
    let status: String
}

nonisolated private struct ApprovalRespondParams: Encodable, Sendable {
    let sessionID: RuntimeSessionID
    let profile: String
    let choice: String
    let promptID: String
    let executionGeneration: Int

    private enum CodingKeys: String, CodingKey {
        case choice, profile
        case sessionID = "session_id"
        case promptID = "prompt_id"
        case executionGeneration = "execution_generation"
    }
}

extension Gateway {
    func respondToClarify(_ promptID: String, with answer: String, in session: RuntimeSessionID, profile: String) async throws {
        let fences = try await fences(of: session, profile: profile)
        let params: [String: JSONValue] = ["session_id": .string(session.rawValue), "profile": .string(profile), "prompt_id": .string(promptID), "answer": .string(answer), "execution_generation": .number(Double(fences.executionGeneration))]
        _ = try await call("clarify.respond", params, as: JSONValue.self)
    }

    func respondToApproval(_ requestID: String, with choice: String, in session: RuntimeSessionID, profile: String) async throws -> ApprovalRespondReply {
        let fences = try await fences(of: session, profile: profile)
        return try await call("approval.respond", ApprovalRespondParams(sessionID: session, profile: profile, choice: choice, promptID: requestID, executionGeneration: fences.executionGeneration), as: ApprovalRespondReply.self)
    }
}

nonisolated private struct ClarifyParams: Decodable {
    struct Question: Decodable {
        let qid: String
        let question: String
        let choices: [String]?
        let multiSelect: Bool?

        private enum CodingKeys: String, CodingKey {
            case qid, question, choices
            case multiSelect = "multi_select"
        }
    }

    let questions: [Question]
}

nonisolated private struct PathCompletions: Decodable, Sendable {
    let items: [PathCompletion]
}

nonisolated private struct HistoryPage: Decodable, Sendable {
    let messages: [HistoryRow]
}

nonisolated func history(of stored: StoredSessionID, profile: String, on server: URL, with urlSession: URLSession, limit: Int = 500, offset: Int = 0) async throws -> [HistoryRow] {
    try await fetch(historyRequest(of: stored, profile: profile, on: server, limit: limit, offset: offset), with: urlSession, as: HistoryPage.self).messages
}

nonisolated func botChatRetirement(at date: Date = .now) -> [(operation: String, payload: [String: JSONValue])] {
    // Hermes refuses to retitle a hidden "Bot Chat", delivers to that exact title even when archived, and falls back to "Bot Chat #N" rows.
    let title = String(localized: "Bot Chat until \(date.formatted(date: .abbreviated, time: .omitted))")
    return [
        ("sidebar", ["hidden": .bool(false)]),
        ("rename", ["title": .string(title)]),
        ("archive", ["archived": .bool(true)]),
    ]
}

nonisolated private struct ReactReply: Decodable, Sendable {
    let rowID: Int
    let reactions: [Reaction]

    private enum CodingKeys: String, CodingKey {
        case reactions
        case rowID = "row_id"
    }
}

nonisolated private struct ContextBreakdown: Decodable, Sendable {
    let categories: [ContextCategory]
}

nonisolated private struct CompressReply: Decodable, Sendable {
    struct Summary: Decodable, Sendable {
        let headline: String?
    }

    let summary: Summary?
}

nonisolated func historyRequest(of stored: StoredSessionID, profile: String, on server: URL, limit: Int, offset: Int = 0) -> URLRequest {
    var request = hermesRequest("api/sessions/\(stored.rawValue)/messages", on: server)
    request.url?.append(queryItems: [
        URLQueryItem(name: "profile", value: profile),
        URLQueryItem(name: "order", value: "latest"),
        URLQueryItem(name: "limit", value: String(limit)),
        URLQueryItem(name: "offset", value: String(offset)),
        URLQueryItem(name: "include_compacted", value: "true"),
        URLQueryItem(name: "inline_images", value: "false"),
    ])
    return request
}

nonisolated private struct EventPayload: Sendable {
    var text: String?
    var message: String?
    var name: String?
    var toolID: String?
    var context: String?
    var arguments: String?
    var result: String?
    var summary: String?
    var duration: TimeInterval?
    var percent: Int?
    var imagePath: String?
    var todos: [TodoItem]?
    var revision: Int?
    var status: String?
    var error: String?
    var failureReason: String?
    var errorSurface: LimitFailure.Surface?
    var partial: Bool?
    var reasoning: String?
    var id: String?
    var requestIDs: [String]?
    var usage: ContextUsage?
}

nonisolated extension EventPayload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case text, message, name, context, args, result, summary, percent, todos, revision, status, error, reasoning, id, partial, usage
        case toolID = "tool_id"
        case argsText = "args_text"
        case resultText = "result_text"
        case duration = "duration_s"
        case imagePath = "image_path"
        case failureReason = "failure_reason"
        case errorSurface = "error_surface"
        case requestIDs = "request_ids"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let args = try? container.decodeIfPresent(JSONValue.self, forKey: .args)
        let result = try? container.decodeIfPresent(JSONValue.self, forKey: .result)
        text = try? container.decodeIfPresent(String.self, forKey: .text)
        message = try? container.decodeIfPresent(String.self, forKey: .message)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        toolID = try? container.decodeIfPresent(String.self, forKey: .toolID)
        context = try? container.decodeIfPresent(String.self, forKey: .context)
        arguments = (try? container.decodeIfPresent(String.self, forKey: .argsText)) ?? args.flatMap { try? encoder.encode($0) }.map { String(decoding: $0, as: UTF8.self) }
        if case .string(let value) = result {
            self.result = value
        } else {
            self.result = result.flatMap { try? encoder.encode($0) }.map { String(decoding: $0, as: UTF8.self) } ?? (try? container.decodeIfPresent(String.self, forKey: .resultText))
        }
        summary = try? container.decodeIfPresent(String.self, forKey: .summary)
        duration = try? container.decodeIfPresent(Double.self, forKey: .duration)
        percent = try? container.decodeIfPresent(Int.self, forKey: .percent)
        imagePath = try? container.decodeIfPresent(String.self, forKey: .imagePath)
        todos = try? container.decodeIfPresent([TodoItem].self, forKey: .todos)
        revision = try? container.decodeIfPresent(Int.self, forKey: .revision)
        status = try? container.decodeIfPresent(String.self, forKey: .status)
        error = try? container.decodeIfPresent(String.self, forKey: .error)
        failureReason = try? container.decodeIfPresent(String.self, forKey: .failureReason)
        let snakeCase = JSONDecoder()
        snakeCase.keyDecodingStrategy = .convertFromSnakeCase
        errorSurface = (try? container.decodeIfPresent(JSONValue.self, forKey: .errorSurface)).flatMap { try? encoder.encode($0) }.flatMap { try? snakeCase.decode(LimitFailure.Surface.self, from: $0) }
        partial = try? container.decodeIfPresent(Bool.self, forKey: .partial)
        reasoning = try? container.decodeIfPresent(String.self, forKey: .reasoning)
        id = try? container.decodeIfPresent(String.self, forKey: .id)
        requestIDs = try? container.decodeIfPresent([String].self, forKey: .requestIDs)
        usage = try? container.decodeIfPresent(ContextUsage.self, forKey: .usage)
    }
}
