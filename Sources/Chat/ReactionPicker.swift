import SwiftUI

struct ReactionPicker: View {
    let target: ReactionTarget

    var body: some View {
        #if os(iOS)
        ControlGroup {
            ForEach(Reaction.palette, id: \.self) { emoji in
                Toggle(emoji, isOn: Binding(get: { target.mine == emoji }, set: { _ in target.react(target.mine == emoji ? nil : emoji) }))
            }
        }
        .controlGroupStyle(.palette)
        #else
        Menu("React", systemImage: "face.smiling") {
            ForEach(Reaction.palette, id: \.self) { emoji in
                Toggle(emoji, isOn: Binding(get: { target.mine == emoji }, set: { _ in target.react(target.mine == emoji ? nil : emoji) }))
            }
        }
        #endif
    }
}
