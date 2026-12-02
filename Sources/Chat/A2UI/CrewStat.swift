import A2UICore
import SwiftUI

struct CrewStat: View {
    let node: Node

    var body: some View {
        let items = (node.array(for: "items") ?? []).compactMap { $0 as? ResolvedDictionary }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12, alignment: .top)], spacing: 12) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                let tint = crewTones[item.string(for: "tone") ?? ""] ?? .secondary
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if let symbol = systemSymbol(item.string(for: "symbol")) {
                            Image(systemName: symbol)
                        }
                        Text(item.string(for: "label") ?? "")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    Text(item.string(for: "value") ?? "")
                        .font(.title.bold())
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                    if let delta = item.string(for: "delta") {
                        Text(delta)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(tint)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.fill.quaternary, in: .rect(cornerRadius: 16))
                .accessibilityElement(children: .combine)
            }
        }
    }
}
