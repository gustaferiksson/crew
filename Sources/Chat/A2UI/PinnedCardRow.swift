import SwiftUI

struct PinnedCardRow: View {
    let surfaces: SurfaceStore
    let cards: [ChatPins.PinnedCard]
    let fallbackTitle: String
    let margin: CGFloat
    @Binding var openedCard: OpenedCard?
    let keep: (String) -> Void
    let unpin: (String) -> Void

    @State private var width = CGFloat.infinity
    @State private var contentWidth = CGFloat.infinity
    @ScaledMetric private var sharedWidth: CGFloat = 240

    var body: some View {
        let available = max(0, width - 2 * margin)
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(cards, id: \.surface) { card in
                    if let model = surfaces.processor.surfaceGroupModel[card.surface] {
                        PinnedCardChip(
                            model: model,
                            fallbackTitle: fallbackTitle,
                            isKept: card.isKept,
                            openedCard: $openedCard,
                            keep: { keep(card.surface) },
                            unpin: { unpin(card.surface) }
                        )
                        .frame(maxWidth: cards.count > 1 ? min(sharedWidth, available) : available)
                        .transition(.scale(0.5, anchor: .leading).combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, margin)
            .padding(.vertical, 8)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { contentWidth = $0 }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(maxWidth: contentWidth)
        .padding(.vertical, -8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }
}
