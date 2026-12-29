import A2UICore
import A2UISwiftUI
import SwiftUI

extension EnvironmentValues {
    @Entry var pinKey: String?
    #if os(iOS)
    @Entry var openedCard: Binding<OpenedCard?>?
    #endif
    @Entry var expandedCards: Binding<Set<String>>?
    #if os(macOS)
    @Entry var cardWidths: Binding<[String: CGFloat]>?
    #endif
    @Entry var hiddenHeader: String?
}

nonisolated let chatSpace = "chat"

struct OpenedCard: Equatable {
    let id: String
    var anchor: CGRect
    var chip: String?
}

struct CardSummary {
    let header: String?
    let title: String?
    let subtitle: String?
    let image: URL?
    let symbol: String
    let tone: String?
    let tint: Color
    let checklist: (done: Int, total: Int)?

    init(_ root: Node?) {
        var nodes = root.map { [$0] } ?? []
        var index = 0
        while index < nodes.count {
            nodes += nodes[index].allChildNodes
            index += 1
        }
        let header = nodes.first { $0.type == "Header" }
        let text = nodes.first { $0.type == "Text" }
        let boxes = nodes.filter { $0.type == "CheckBox" }
        checklist = boxes.count > 1 ? (boxes.count { $0.bool(for: "value") == true }, boxes.count) : nil
        let line = text?.string(for: "text")?.split(whereSeparator: \.isNewline).first.map { String(cardMarkdown(String($0)).characters) }
        self.header = header?.id
        title = [header?.string(for: "title"), line].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
        subtitle = header?.string(for: "subtitle")?.trimmingCharacters(in: .whitespaces).split(whereSeparator: \.isNewline).first.map(String.init)
        image = header?.string(for: "image").flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
        symbol = systemSymbol(header?.string(for: "symbol")) ?? "rectangle.on.rectangle"
        tone = header?.string(for: "tone")
        tint = crewTones[tone ?? ""] ?? .accentColor
    }
}

struct PinnedCardChip: View {
    @ObservedObject var model: SurfaceViewModel
    let fallbackTitle: String
    let isKept: Bool
    @Binding var openedCard: OpenedCard?
    let keep: () -> Void
    let unpin: () -> Void

    @State private var frame = CGRect.zero
    @ScaledMetric private var tile: CGFloat = 24
    #if os(iOS)
    @ScaledMetric private var height: CGFloat = 36
    #else
    @ScaledMetric private var height: CGFloat = 30
    #endif

    var body: some View {
        let summary = CardSummary(model.rootNode)
        HStack(spacing: 0) {
            Button {
                openedCard = OpenedCard(id: model.surfaceID, anchor: openedCard?.anchor ?? frame, chip: openedCard == nil ? model.surfaceID : openedCard?.chip)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: summary.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: tile, height: tile)
                        .background(summary.tint.gradient, in: .circle)
                        .accessibilityHidden(true)
                    Text(summary.title ?? fallbackTitle)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                    if let checklist = summary.checklist {
                        Text("\(checklist.done) of \(checklist.total)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
                .padding(.leading, (height - tile) / 2)
                .padding(.trailing, 4)
                .frame(minHeight: height)
                .contentShape(.rect)
            }
            .help(summary.title ?? fallbackTitle)
            .accessibilityLabel(summary.title ?? fallbackTitle)
            .accessibilityValue(summary.checklist.map { Text("Pinned card, \($0.done) of \($0.total) done") } ?? Text("Pinned card"))
            .accessibilityHint("Shows the card")
            .accessibilityAction(named: "Unpin", unpin)
            Button("Unpin", systemImage: "xmark", action: unpin)
                .labelStyle(.iconOnly)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: height - 4, height: height)
                .contentShape(.rect)
                .help("Unpin")
        }
        .buttonStyle(.plain)
        .background { Color.clear.glassEffect(.regular.interactive(), in: .capsule) }
        .contentShape(.capsule)
        .contextMenu {
            if !isKept {
                Button("Keep Pinned", systemImage: "pin", action: keep)
            }
            Button("Unpin", systemImage: "pin.slash", action: unpin)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(chatSpace)) } action: {
            frame = $0
            if openedCard?.chip == model.surfaceID { openedCard?.anchor = $0 }
        }
    }
}

struct PinnedCardContent: View {
    let surfaces: SurfaceStore
    let id: String
    let fallbackTitle: String
    let pinned: ChatPins.PinnedCard?
    let togglePin: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    #if os(macOS)
    @State private var tableWidth: CGFloat = 0
    #endif

    var body: some View {
        #if os(iOS)
        if let model = surfaces.processor.surfaceGroupModel[id] {
            NavigationStack {
                card(model)
                    .navigationTitle(Text(CardSummary(model.rootNode).title ?? fallbackTitle))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(role: .close) { dismiss() }
                        }
                        if let togglePin {
                            ToolbarItem(placement: .primaryAction) {
                                pinButton(togglePin)
                            }
                        }
                    }
            }
            .frame(idealWidth: 440, idealHeight: 560)
            .presentationCompactAdaptation(.sheet)
            .presentationDetents([.medium, .large])
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        #else
        if let model = surfaces.processor.surfaceGroupModel[id] {
            card(model)
                .onPreferenceChange(TableWidth.self) { tableWidth = $0 }
                .frame(width: min(max(440, tableWidth + 40), 800))
                .frame(maxHeight: 640)
                .fixedSize(horizontal: false, vertical: true)
                .toolbar {
                    if let togglePin {
                        ToolbarItem(placement: .destructiveAction) {
                            pinButton(togglePin)
                        }
                    }
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        #endif
    }

    private func pinButton(_ togglePin: @escaping () -> Void) -> some View {
        Button(pinned == nil ? "Pin" : pinned?.isKept == true ? "Unpin" : "Keep Pinned", systemImage: pinned?.isKept == true ? "pin.slash" : "pin", action: togglePin)
    }

    private func card(_ model: SurfaceViewModel) -> some View {
        ScrollView {
            Surface(viewModel: model, catalogs: crewCatalogs)
                .id(surfaces.owners[id])
                .environment(\.surfaceChoice, surfaces.choices[id])
                .environment(\.cardModel, model)
                .disabled(surfaces.isBusy)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
