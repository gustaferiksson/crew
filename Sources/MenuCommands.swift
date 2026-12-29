#if os(macOS)
import SwiftUI

struct NewChatCommands: View {
    let servers: Servers
    let scenes: Scenes
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let online = servers.all.filter { $0.connection.state == .connected }
        Button("New Bot…") { open(.bot) }
            .keyboardShortcut("n")
            .disabled(online.isEmpty)
        Button("New Room…") { open(.group) }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(!online.contains { $0.groups.isSupported })
    }

    private func open(_ kind: Scenes.NewChat) {
        scenes.newChat = kind
        openWindow(id: "main")
    }
}

struct InspectorCommand: View {
    @FocusedBinding(\.inspector) private var isPresented

    var body: some View {
        Button(isPresented == true ? "Hide Inspector" : "Show Inspector") {
            isPresented?.toggle()
        }
        .keyboardShortcut("i", modifiers: [.control, .command])
        .disabled(isPresented == nil)
    }
}

struct PinnedCardCommand: View {
    @FocusedValue(\.pinnedCards) private var cards
    @FocusedBinding(\.shownPinnedCard) private var shown

    var body: some View {
        if let cards, cards.count > 1 {
            Menu("Show Pinned Card") {
                ForEach(cards) { card in
                    Button(card.title) { shown = card.id }
                }
            }
        } else {
            Button("Show Pinned Card") { shown = cards?.first?.id }
                .disabled(cards?.isEmpty != false)
        }
    }
}

struct PinnedCardItem: Identifiable, Equatable {
    let id: String
    let title: String
}

struct ActiveNowCommand: View {
    @FocusedBinding(\.showsActiveOnly) private var isOn

    var body: some View {
        Button(isOn == true ? "Show All Bots" : "Show Only Active Bots") {
            isOn?.toggle()
        }
        .keyboardShortcut("l")
        .disabled(isOn == nil)
    }
}

extension FocusedValues {
    @Entry var inspector: Binding<Bool>?
    @Entry var pinnedCards: [PinnedCardItem]?
    @Entry var shownPinnedCard: Binding<String?>?
    @Entry var showsActiveOnly: Binding<Bool>?
}
#endif
