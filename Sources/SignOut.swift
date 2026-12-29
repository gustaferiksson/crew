import SwiftUI

struct SignOut: DynamicProperty {
    @Environment(Servers.self) private var servers
    @Environment(PushCenter.self) private var push
    @Environment(ChatDrafts.self) private var drafts
    @Environment(ChatPins.self) private var pins
    @Environment(DismissedDeliveries.self) private var dismissedDeliveries
    @Environment(RoomLayout.self) private var layout
    @Environment(CardState.self) private var cardState: CardState?
    @Environment(CardTimers.self) private var cardTimers: CardTimers?

    func callAsFunction(_ server: Server) async {
        let isOnly = !servers.hasSeveral
        let rooms = server.groups.rooms
        let chats = server.bots.bots.map(\.id) + rooms.map(\.selectionID)
        await push.unregister(on: server)
        await servers.remove(server)

        guard isOnly else {
            for room in rooms { layout.clear(room.id) }
            let stored = Set(drafts.texts.keys).union(pins.chats.keys).union(cardState?.chats.keys.map(\.self) ?? []).union(cardTimers?.chats ?? [])
            let ownerless = stored.filter { !$0.hasPrefix("group:") && servers.owner(of: $0) == nil }
            for chat in ownerless.union(chats) {
                drafts.clear(chat)
                pins.clear(chat)
                cardState?.clear(chat)
                cardTimers?.clear(chat)
                await push.cancelTimers(chat: chat)
            }
            return
        }
        drafts.reset()
        pins.reset()
        dismissedDeliveries.reset()
        layout.reset()
        cardState?.reset()
        cardTimers?.reset()
        await push.cancelTimers(chat: nil)
    }
}
