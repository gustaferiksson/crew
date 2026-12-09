import Foundation
import Testing

@Test @MainActor func messageSentWhileOfflineStaysQueued() async throws {
    let server = try #require(URL(string: "https://hermes.invalid"))
    let bot = Bot(name: "crew-test", displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false, canonicalSession: nil, meta: BotMeta(), metaRevision: 1)
    let session = ChatSession(bot: bot, gateway: Gateway(server: server, urlSession: .shared) { throw CancellationError() }, urlSession: .shared)

    session.send("hello", mode: .queue)
    await session.attach()

    #expect(session.transcript.waiting.map { $0.prompt?.text } == ["hello"])
    #expect(session.returned.isEmpty)
}
