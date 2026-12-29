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
    @FocusedBinding(\.showsPinnedCard) private var isPresented

    var body: some View {
        Button("Show Pinned Card") { isPresented = true }
            .disabled(isPresented == nil)
    }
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
    @Entry var showsPinnedCard: Binding<Bool>?
    @Entry var showsActiveOnly: Binding<Bool>?
}
#endif
