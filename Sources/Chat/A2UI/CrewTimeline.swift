import A2UICore
import SwiftUI

struct CrewTimeline: View {
    let node: Node

    var body: some View {
        let items = (node.array(for: "items") ?? []).compactMap { $0 as? ResolvedDictionary }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                let isLast = index == items.count - 1
                let symbol = systemSymbol(item.string(for: "symbol")) ?? (item.bool(for: "done") == true ? "checkmark.circle.fill" : "circle")
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 4) {
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(crewTones[item.string(for: "tone") ?? ""] ?? .accentColor)
                            .frame(width: 24, height: 24)
                        if !isLast {
                            Capsule()
                                .fill(.fill.secondary)
                                .frame(width: 2)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.string(for: "time") ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(item.string(for: "title") ?? "")
                            .fontWeight(.medium)
                        if let detail = item.string(for: "detail") {
                            Text(detail)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, isLast ? 0 : 16)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
