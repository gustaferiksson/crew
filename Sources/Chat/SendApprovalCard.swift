import SwiftUI

struct SendApprovalCard: View {
    let send: SendApproval
    let botName: String
    let respond: (ApprovalChoice) -> Void

    @State private var showsFullText = false
    @State private var expandedRecipients: Set<String> = []
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.requestDeadline) private var deadline

    private static let collapsedRecipients = 3

    private var connection: String {
        connectionLooks[send.server]?.title ?? send.server.capitalized
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label(send.title, systemImage: "envelope.fill")
                    .font(.subheadline.weight(.semibold))
                Text("\(botName)\u{2019}s \(connection)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                RequestDeadlineLine()
            }
            .layoutPriority(2)
            if send.isCutShort {
                Label("Preview cut short by Hermes", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
                    .layoutPriority(2)
            }
            ViewThatFits(in: .vertical) {
                details
                ScrollView {
                    details
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicatorsFlash(onAppear: true)
            }
            .layoutPriority(1)
            ViewThatFits {
                HStack(spacing: 8) { buttons }
                VStack(spacing: 8) { buttons }
            }
            .buttonBorderShape(.capsule)
            .buttonSizing(.flexible)
            .layoutPriority(2)
        }
        .padding(16)
        .background { Color.clear.glassEffect(in: .rect(cornerRadius: 28)) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Deny", role: .cancel) { respond(.deny) }
            .buttonStyle(.bordered)
        Button("Allow Once") { respond(.once) }
            .buttonStyle(.borderedProminent)
            .disabled(deadline?.isExpired == true)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            if send.isSavedDraft {
                Text("Sends a saved draft. Its content isn\u{2019}t shown here.")
                    .font(.callout)
            } else if send.recipients.allSatisfy({ $0.values.isEmpty }) {
                Text("Recipients not shown")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.orange)
            }
            ForEach(send.recipients, id: \.label) { recipientRow($0) }
            if let subject = send.subject {
                row("Subject", subject, weight: .semibold)
            }
            if !send.attachments.isEmpty {
                recipientRow(.init(label: "Attachments", values: send.attachments))
            }
            ForEach(send.others, id: \.label) { field in
                row(field.label, field.values.joined(separator: ", "))
            }
            if let body = send.body {
                Divider()
                CappedText(text: body, isExpanded: $showsFullText)
                if send.isHTML {
                    Text("HTML message, shown as text")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if let raw = send.rawArguments, !raw.isEmpty {
                Divider()
                CappedText(text: raw, font: .footnote.monospaced(), isExpanded: $showsFullText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: 12))
    }

    private func recipientRow(_ field: SendApproval.Field) -> some View {
        let isOpen = expandedRecipients.contains(field.label)
        let shown = isOpen ? field.values : Array(field.values.prefix(Self.collapsedRecipients))
        let hidden = field.values.count - shown.count
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(field.label)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, address in
                    Text(verbatim: address)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if hidden > 0 {
                    Button("+\(hidden) more") { expandedRecipients.insert(field.label) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                } else if isOpen {
                    Button("Show Fewer") { expandedRecipients.remove(field.label) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.callout)
    }

    private func row(_ label: String, _ value: String, weight: Font.Weight = .regular) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .fontWeight(weight)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}
