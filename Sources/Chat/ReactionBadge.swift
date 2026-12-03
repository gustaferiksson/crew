import SwiftUI

struct ReactionBadge: View {
    let reactions: [Reaction]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(reactions.sorted { $0.author < $1.author }, id: \.author) { reaction in
                Text(reaction.emoji)
            }
        }
        .font(.footnote)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().strokeBorder(.separator))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reactions.map { $0.author == "user" ? String(localized: "You reacted \($0.emoji)") : String(localized: "Bot reacted \($0.emoji)") }.joined(separator: ", "))
    }
}
