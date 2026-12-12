import SwiftUI

struct ApprovalArgumentRow: View {
    let row: ApprovalContent.Row

    @State private var isExpanded = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !row.value.contains("\n") {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    label
                    Text(verbatim: row.value)
                        .font(.callout)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                label
                CappedText(text: row.value, lines: 3, moreLabel: "Show More", isExpanded: $isExpanded)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var label: some View {
        Text(verbatim: row.label)
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}
