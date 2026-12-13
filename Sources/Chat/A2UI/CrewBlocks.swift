import A2UICore
import SwiftUI

struct CrewHeader: View {
    let node: Node

    @Environment(\.hiddenHeader) private var hiddenHeader

    var body: some View {
        if hiddenHeader != node.id { header }
    }

    @ViewBuilder private var header: some View {
        let subtitle = node.string(for: "subtitle")
        let tint = crewTones[node.string(for: "tone") ?? ""] ?? .accentColor
        VStack(alignment: .leading, spacing: 16) {
            if let url = node.string(for: "image").flatMap(URL.init(string:)), url.scheme == "https" {
                CachedImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        Rectangle().fill(.fill.tertiary)
                    }
                }
                .frame(height: 160)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 12))
                .accessibilityHidden(true)
            }
            HStack(spacing: 12) {
                if let symbol = systemSymbol(node.string(for: "symbol")) {
                    Image(systemName: symbol)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(tint.gradient, in: .rect(cornerRadius: 12))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(node.string(for: "title") ?? "")
                        .font(.title3.weight(.semibold))
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct CrewImage: View {
    let node: Node

    var body: some View {
        Group {
            if let url = node.string(for: "url").flatMap(URL.init(string:)), url.scheme == "https" {
                CardImage(url: url, variant: node.string(for: "variant") ?? "mediumFeature", fit: node.string(for: "fit") ?? "fill")
            } else {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 40, minHeight: 40)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(node.string(for: "description") ?? "Image")
        .accessibilityAddTraits(.isImage)
    }
}

struct CrewSteps: View {
    let node: Node

    @Environment(\.cardModel) private var model

    var body: some View {
        let items = node.array(for: "items") ?? []
        VStack(alignment: .leading, spacing: 16) {
            ForEach(items.indices, id: \.self) { index in
                let timed = items[index] as? ResolvedDictionary
                let text = timed?.string(for: "text") ?? items[index] as? String ?? ""
                let seconds = timed?.double(for: "seconds") ?? 0
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(index + 1, format: .number)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(.tint, in: .circle)
                        Text(cardMarkdown(text))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                    if let model, seconds > 0 {
                        CardTimerRow(model: model, id: "\(node.id)-\(index + 1)", title: nil, name: String(localized: "Step \(index + 1)"), alert: text, seconds: seconds)
                            .padding(.leading, 36)
                    }
                }
            }
        }
    }
}

struct CrewBadge: View {
    let node: Node

    var body: some View {
        let tint = crewTones[node.string(for: "tone") ?? ""] ?? .secondary
        HStack(spacing: 4) {
            if let symbol = systemSymbol(node.string(for: "symbol")) {
                Image(systemName: symbol)
            }
            Text(node.string(for: "text") ?? "")
                .contentTransition(.numericText())
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.16), in: .capsule)
        .fixedSize()
    }
}

enum TableSizing {
    case natural
    case fitted
}

struct TablePending {
    var header = false
    var rows = 0
}

struct CrewTable: View {
    let columns: [AttributedString]
    let rows: [[AttributedString]]
    let sizing: TableSizing
    let pending: TablePending

    @Environment(\.displayScale) private var displayScale
    @State private var width: CGFloat = 0
    @State private var natural: CGFloat = 0
    @State private var isScrolling = false

    init(columns: [AttributedString], rows: [[AttributedString]], sizing: TableSizing = .natural, pending: TablePending = TablePending()) {
        self.columns = columns
        self.rows = rows
        self.sizing = sizing
        self.pending = pending
    }

    init(_ table: MarkdownTable) {
        self.init(columns: table.rows.first ?? [], rows: Array(table.rows.dropFirst()), sizing: .fitted)
    }

    init(_ partial: PartialTable) {
        self.init(
            columns: (partial.columns ?? Array(repeating: "Column", count: 3)).map { AttributedString($0) },
            rows: partial.rows.map { $0.map { AttributedString($0) } },
            sizing: Self.cardSizing,
            pending: TablePending(header: partial.columns == nil, rows: partial.rows.isEmpty ? 2 : 1)
        )
    }

    init(node: Node) {
        self.init(
            columns: (node.array(for: "columns") ?? []).map { AttributedString($0 as? String ?? "") },
            rows: (node.array(for: "rows") ?? []).map { (($0 as? ResolvedArray)?.elements ?? []).map { AttributedString($0 as? String ?? "") } },
            sizing: Self.cardSizing
        )
    }

    #if os(macOS)
    private static let cardSizing = TableSizing.natural
    #else
    private static let cardSizing = TableSizing.fitted
    #endif

    var body: some View {
        let numeric = columns.indices.map { column in
            rows.allSatisfy { row in column >= row.count || row[column].characters.first.map { $0.isNumber || "-+−$€£¥".contains($0) } ?? true }
        }
        let rowCount = rows.count + pending.rows
        ScrollView(.horizontal) {
            TableLayout(
                columnCount: columns.count,
                cap: sizing == .fitted ? 360 : 240,
                availableWidth: sizing == .fitted && width > 0 ? width : nil,
                trailingColumns: numeric,
                hairline: 1 / displayScale
            ) {
                ForEach(columns.indices, id: \.self) { column in
                    Text(columns[column])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .redacted(reason: pending.header ? .placeholder : [])
                }
                ForEach(0..<rowCount, id: \.self) { row in
                    ForEach(columns.indices, id: \.self) { column in
                        let isPending = row >= rows.count
                        Text(isPending ? AttributedString("Placeholder") : rows[row].indices.contains(column) ? rows[row][column] : AttributedString())
                            .font(.subheadline)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .fontWeight(column == 0 ? .medium : .regular)
                            .redacted(reason: isPending ? .placeholder : [])
                    }
                }
                ForEach(0..<rowCount, id: \.self) { _ in
                    Rectangle().fill(.separator)
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { natural = $0 }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onScrollPhaseChange { _, phase in isScrolling = phase != .idle }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .preference(key: TableWidth.self, value: natural)
        .preference(key: TableScrolling.self, value: isScrolling)
    }
}

struct CrewKeyValue: View {
    let node: Node

    var body: some View {
        let items = (node.array(for: "items") ?? []).compactMap { $0 as? ResolvedDictionary }
        let isStacked = items.contains { ($0.string(for: "key") ?? "").count + ($0.string(for: "value") ?? "").count > 40 }
        VStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                if index > 0 {
                    Divider()
                }
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    if let symbol = systemSymbol(items[index].string(for: "symbol")) {
                        Image(systemName: symbol)
                            .foregroundStyle(.tint)
                            .frame(width: 24)
                    }
                    let key = items[index].string(for: "key") ?? ""
                    let value = items[index].string(for: "value") ?? ""
                    if isStacked {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(key)
                            Text(value)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .contentTransition(.numericText())
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(key)
                        Spacer(minLength: 16)
                        Text(value)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .multilineTextAlignment(.trailing)
                    }
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
