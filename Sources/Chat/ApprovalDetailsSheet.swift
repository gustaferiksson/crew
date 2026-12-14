import SwiftUI

struct ApprovalDetailsSheet: View {
    let request: ApprovalRequest
    let botName: String
    let respond: (ApprovalChoice, String?) -> Void
    let done: () -> Void

    private var content: ApprovalContent {
        ApprovalContent(command: request.command, description: request.description, actor: request.requester ?? botName, connectionTitle: { connectionLooks[$0]?.title }, subject: request.subject, risk: request.risk)
    }

    var body: some View {
        let content = content
        #if os(iOS)
        NavigationStack {
            column(content)
                .navigationTitle("Request Details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: done)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    ApprovalActions(request: request, content: content, mode: content.canAllow ? .allow : .denyOnly, respond: respond)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                }
        }
        #else
        VStack(spacing: 0) {
            column(content, title: "Request Details")
            Divider()
            HStack {
                Button("Done", action: done)
                    .keyboardShortcut(.cancelAction)
                ApprovalActions(request: request, content: content, mode: content.canAllow ? .allow : .denyOnly, respond: respond)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(minWidth: 420, idealWidth: 552, maxWidth: 640, minHeight: 360, idealHeight: 520)
        #endif
    }

    private func column(_ content: ApprovalContent, title: LocalizedStringKey? = nil) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let title {
                    Text(title)
                        .font(.headline)
                }
                Text(content.question)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                fullText(content)
                technical(content)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }

    @ViewBuilder
    private func fullText(_ content: ApprovalContent) -> some View {
        if let incomplete = content.incomplete {
            Text(incomplete == .cutShort ? "Hermes sent an incomplete preview." : "Crew couldn\u{2019}t read the arguments.")
            if let fragment = content.fragment {
                ApprovalCode(text: fragment, font: .callout)
                    .textSelection(.enabled)
            }
        }
        if let summary = content.summary {
            Text(summary)
                .foregroundStyle(.secondary)
        }
        if let proposal = content.proposal {
            if content.isCode {
                ApprovalCode(text: proposal, font: .callout)
                    .textSelection(.enabled)
            } else {
                ApprovalLine(prefix: content.proposalPrefix, text: proposal)
            }
        }
        ForEach(content.recipients, id: \.label) { row in
            ApprovalLine(prefix: row.label, text: row.value)
                .font(.subheadline)
        }
        ForEach([content.when, content.location].compactMap { $0 }, id: \.self) { text in
            Text(verbatim: text)
                .font(.subheadline)
        }
        if let note = content.note {
            Text(verbatim: note)
        }
        if let option = content.option {
            Text(verbatim: option)
                .font(.subheadline)
        }
    }

    @ViewBuilder
    private func technical(_ content: ApprovalContent) -> some View {
        if !content.settings.isEmpty {
            section(String(localized: "Settings")) { Text(verbatim: content.settings.joined(separator: " \u{00B7} ")) }
        }
        ForEach(content.identifiers, id: \.label) { row in
            section(row.label) { mono(row.value) }
        }
        if !content.arguments.isEmpty {
            section(String(localized: "Arguments")) { mono(argumentBlock(content.arguments)) }
        }
        if let gate = content.gate {
            section(String(localized: "Tool")) {
                mono(gate.tool + " \u{00B7} " + gate.server)
                if content.isUntrusted {
                    Text("Hermes marks this server as untrusted.")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(.top, 8)
    }

    private func mono(_ text: String) -> some View {
        ApprovalCode(text: text, font: .callout)
            .textSelection(.enabled)
    }

    private func argumentBlock(_ rows: [ApprovalContent.Row]) -> String {
        let width = (rows.map(\.label.count).max() ?? 0) + 2
        return rows.map { $0.label.padding(toLength: width, withPad: " ", startingAt: 0) + $0.value }.joined(separator: "\n")
    }
}
