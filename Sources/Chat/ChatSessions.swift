import Foundation
import Observation

@Observable
final class ChatSessions {
    private(set) var sessions: [Bot.ID: ChatSession]
    private var gateway: Gateway?
    private var runs: [Bot.ID: Task<Void, Never>] = [:]
    private var awaitedPayments: [Bot.ID: String] = [:]

    init(fixture sessions: [Bot.ID: ChatSession] = [:]) {
        self.sessions = sessions
    }

    func open(_ bot: Bot, seed: @autoclosure () -> Transcript?, on gateway: Gateway, urlSession: URLSession) {
        if self.gateway !== gateway {
            reset()
            self.gateway = gateway
        }
        guard sessions[bot.id] == nil else { return }
        let session = ChatSession(bot: bot, seed: seed() ?? Transcript(), gateway: gateway, urlSession: urlSession)
        sessions[bot.id] = session
        if let requestID = awaitedPayments.removeValue(forKey: bot.id) { session.expectPayment(requestID) }
        runs[bot.id] = Task { await session.run() }
    }

    func expectPayment(_ requestID: String, for bot: Bot.ID) {
        guard let session = sessions[bot] else { return awaitedPayments[bot] = requestID }
        session.expectPayment(requestID)
    }

    func sync(with bots: [Bot], statuses: [Bot.ID: BotStatus]) {
        for bot in bots {
            sessions[bot.id]?.sync(to: bot.canonicalSession?.position)
            sessions[bot.id]?.update(busy: statuses[bot.id]?.isBusy == true)
        }
    }

    func status(of bot: Bot.ID, in store: BotStore) -> BotStatus {
        let status = store.statuses[bot] ?? .idle
        guard status == .idle || status == .unread, let session = sessions[bot], let last = session.transcript.turns.last else { return status }
        if last.status == .streaming, session.failure == nil { return .working }
        return last.status == .error && last.id != session.seenFailure ? .failed : status
    }

    func summary(of bot: Bot, in store: BotStore) -> BotSummary {
        let last = sessions[bot.id].flatMap { $0.showsSeed ? nil : $0.visible.lastMessage } ?? store.previews[bot.id]
        let text = String((last?.text ?? bot.canonicalSession?.preview.map { noticeText(kind: nil, content: $0) ?? Prompt(raw: $0, sentAt: .now).text } ?? "").prefix(400))
        let plain = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))).map { String($0.characters) } ?? text
        return BotSummary(status: status(of: bot.id, in: store), preview: plain, time: last?.date ?? bot.canonicalSession?.lastActive)
    }

    func isActive(_ bot: Bot, in store: BotStore, at now: Date) -> Bool {
        let summary = summary(of: bot, in: store)
        if case .waiting = summary.status { return true }
        if summary.status == .working { return true }
        // Hermes workers heartbeat every 60 s; 150 s bridges one missed beat, as in Hermes Desktop.
        if let worker = bot.workerActive, now.timeIntervalSince(worker) < 150 { return true }
        return summary.time.map { now.timeIntervalSince($0) < 90 } ?? false
    }

    func reset() {
        for run in runs.values { run.cancel() }
        runs = [:]
        sessions = [:]
        gateway = nil
    }
}

struct BotSummary: Equatable {
    let status: BotStatus
    let preview: String
    let time: Date?
}
