import Foundation
import Testing

nonisolated private struct RecordedRooms: Decodable {
    let rooms: [Room]
}

private func recordedRooms() throws -> [Room] {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../fixtures/rooms/list.json").standardized
    return try decoder.decode(RecordedRooms.self, from: Data(contentsOf: url)).rooms
}

private func bot(_ name: String, minutesAgo: Double, _ meta: BotMeta) -> Bot {
    let session = StoredSessionID(rawValue: "s-\(name)")
    return Bot(
        name: name, displayName: nil, description: nil, model: nil, isDefault: false, hasAvatar: false,
        canonicalSession: CanonicalSession(id: session, resolvedID: session, preview: nil, lastActive: .now.addingTimeInterval(-minutesAgo * 60), messageCount: 1),
        meta: meta, metaRevision: 1
    )
}

@MainActor @Test func pinnedBotsFollowTheirOrderAndANewPinGoesLast() {
    let store = BotStore(fixture: [
        bot("ada", minutesAgo: 1, BotMeta(pinned: true, pinOrder: 1)),
        bot("forge", minutesAgo: 30, BotMeta(pinned: true, pinOrder: 0)),
        bot("quill", minutesAgo: 5, BotMeta(pinned: true)),
        bot("shade", minutesAgo: 2, BotMeta(pinned: true, pinOrder: 2, hidden: true)),
    ], statuses: [:])
    #expect(store.list.favourites.map(\.id) == ["forge", "ada", "quill"])
}

@MainActor @Test func theOrderRoundTripsThroughTheMetaTheServerKeepsAndKeepsDesktopKeys() throws {
    let json = Data(#"{"pinned":true,"pinOrder":3,"groups":["g"]}"#.utf8)
    let meta = try JSONDecoder().decode(BotMeta.self, from: json)
    #expect(meta.pinOrder == 3)

    let written = try JSONDecoder().decode([String: JSONValue].self, from: JSONEncoder().encode(meta))
    #expect(written["pinOrder"] == .number(3))
    #expect(written["groups"] != nil)
}

@MainActor @Test func aMovedPinnedRoomKeepsItsPlaceAcrossARelaunchAndAnUnpinnedOneReturnsLast() throws {
    let rooms = try recordedRooms()
    let file = URL.temporaryDirectory.appending(path: "crew-room-order-\(UUID().uuidString)/room-layout.json")
    let layout = RoomLayout(fileURL: file)
    rooms.forEach(layout.togglePin)
    #expect(layout.pinned(rooms).map(\.id) == rooms.map(\.id), "unordered pins stay newest first")

    layout.movePinned(rooms[2], to: rooms[0], in: rooms)
    #expect(layout.pinned(rooms).map(\.id) == [rooms[2], rooms[0], rooms[1]].map(\.id))

    let relaunched = RoomLayout(fileURL: file)
    #expect(relaunched.pinned(rooms).map(\.id) == [rooms[2], rooms[0], rooms[1]].map(\.id))

    relaunched.movePinned(rooms[2], to: rooms[1], in: rooms)
    #expect(relaunched.pinned(rooms).map(\.id) == [rooms[0], rooms[1], rooms[2]].map(\.id))

    relaunched.togglePin(rooms[0])
    relaunched.togglePin(rooms[0])
    #expect(relaunched.pinned(rooms).map(\.id) == [rooms[1], rooms[2], rooms[0]].map(\.id), "a re-pin goes to the end")
}
