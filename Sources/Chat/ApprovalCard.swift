import SwiftUI

struct ApprovalCard: View {
    let request: ApprovalRequest
    let botName: String
    var asksDenyReason = true
    let respond: (ApprovalChoice, String?) -> Void
    var showDetails: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    private var content: ApprovalContent {
        ApprovalContent(command: request.command, description: request.description, actor: request.requester ?? botName, connectionTitle: { connectionLooks[$0]?.title }, subject: request.subject, risk: request.risk)
    }

    var body: some View {
        let content = content
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(content.source)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 12)
                if content.hasDetails {
                    Button("Details", action: showDetails)
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                }
            }
            .frame(minHeight: ApprovalMetrics.sourceHeight)
            Text(content.question)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(2)
            RequestDeadlineLine()
                .layoutPriority(2)
            ViewThatFits(in: .vertical) {
                lines(content)
                ScrollView {
                    lines(content)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicatorsFlash(onAppear: true)
            }
            .layoutPriority(1)
            ApprovalActions(request: request, content: content, mode: mode(content), asksDenyReason: asksDenyReason, respond: respond, review: showDetails)
                .padding(.top, ApprovalMetrics.actionsGap)
                .layoutPriority(2)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, ApprovalMetrics.bottom)
        .background { Color.clear.glassEffect(in: .rect(cornerRadius: ApprovalMetrics.corner)) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    private func mode(_ content: ApprovalContent) -> ApprovalActions.Mode {
        if content.isEmpty { return .denyOnly }
        return content.needsReview ? .review : .allow
    }

    private func lines(_ content: ApprovalContent) -> some View {
        let limit = typeSize.isAccessibilitySize ? nil : 3
        return VStack(alignment: .leading, spacing: 0) {
            if let summary = content.summary {
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .padding(.top, ApprovalMetrics.proposalGap)
            }
            if content.incomplete != nil {
                Text(content.incomplete == .cutShort ? "Hermes sent an incomplete preview." : "Crew couldn\u{2019}t read the arguments.")
                    .font(.body)
                    .padding(.top, ApprovalMetrics.proposalGap)
            }
            if let proposal = content.proposal {
                if content.isCode {
                    ApprovalCode(text: proposal, font: .subheadline)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 4)
                        .padding(.top, ApprovalMetrics.proposalGap)
                } else {
                    ApprovalLine(prefix: content.proposalPrefix, text: proposal)
                        .font(.body)
                        .lineLimit(limit)
                        .padding(.top, ApprovalMetrics.proposalGap)
                }
            }
            ForEach(content.recipients, id: \.label) { row in
                ApprovalLine(prefix: row.label, text: row.value)
                    .font(.subheadline)
                    .lineLimit(2)
                    .padding(.top, ApprovalMetrics.lineGap)
            }
            ForEach([content.when, content.location].compactMap { $0 }, id: \.self) { text in
                Text(verbatim: text)
                    .font(.subheadline)
                    .padding(.top, ApprovalMetrics.lineGap)
            }
            ForEach([content.note, content.option].compactMap { $0 }, id: \.self) { text in
                Text(verbatim: text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(text == content.note ? 2 : nil)
                    .padding(.top, ApprovalMetrics.lineGap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
