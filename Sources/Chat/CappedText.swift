import SwiftUI

struct CappedText: View {
    let text: String
    var font = Font.callout
    var lines = 12
    var moreLabel = LocalizedStringKey("Show Full Message")
    @Binding var isExpanded: Bool

    @State private var shownHeight = 0.0
    @State private var fullHeight = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: text)
                .font(font)
                .lineLimit(isExpanded ? nil : lines)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: Double.self, of: { $0.size.height }) { shownHeight = $0 }
                .background(alignment: .topLeading) {
                    Text(verbatim: text)
                        .font(font)
                        .fixedSize(horizontal: false, vertical: true)
                        .hidden()
                        .onGeometryChange(for: Double.self, of: { $0.size.height }) { fullHeight = $0 }
                }
            if isExpanded || fullHeight > shownHeight + 1 {
                Button(isExpanded ? "Show Less" : moreLabel) { isExpanded.toggle() }
                    .font(.footnote)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
            }
        }
    }
}
