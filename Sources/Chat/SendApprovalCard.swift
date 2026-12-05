import SwiftUI

struct SendApprovalCard: View {
    let send: SendApproval
    let botName: String
    let respond: (ApprovalChoice) -> Void

    @State private var showsFullBody = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let collapsedLines = 12

    private var connection: String {
        connectionLooks[send.server]?.title ?? send.server.capitalized
    }

    private var isLongBody: Bool {
        guard let body = send.body else { return false }
        return body.count > 600 || body.split(separator: "\n", omittingEmptySubsequences: false).count > Self.collapsedLines
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label("Send email", systemImage: "envelope.fill")
                    .font(.subheadline.weight(.semibold))
                Text("\(botName)\u{2019}s \(connection)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .layoutPriority(2)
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
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(send.recipients, id: \.label) { row($0.label, $0.value) }
                if let subject = send.subject {
                    row("Subject", subject, weight: .semibold)
                }
                ForEach(send.others, id: \.label) { row($0.label, $0.value) }
                if let body = send.body {
                    Divider()
                    Text(verbatim: body)
                        .font(.callout)
                        .lineLimit(showsFullBody ? nil : Self.collapsedLines)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let raw = send.rawArguments, !raw.isEmpty {
                    Text(verbatim: raw)
                        .font(.footnote.monospaced())
                        .lineLimit(showsFullBody ? nil : Self.collapsedLines)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.fill.tertiary, in: .rect(cornerRadius: 12))
            if isLongBody || (send.rawArguments?.count ?? 0) > 600 {
                Button(showsFullBody ? "Show Less" : "Show Full Message") { showsFullBody.toggle() }
                    .font(.footnote)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
            }
            if send.isCutShort {
                Label("Preview cut short by Hermes", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ label: String, _ value: String, weight: Font.Weight = .regular) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .fontWeight(weight)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}
