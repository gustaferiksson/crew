import SwiftUI

struct ApprovalActions: View {
    enum Mode {
        case allow, review, denyOnly
    }

    let request: ApprovalRequest
    let content: ApprovalContent
    let mode: Mode
    var asksDenyReason = false
    let respond: (ApprovalChoice, String?) -> Void
    var review: () -> Void = {}

    @State private var isDenying = false
    @State private var reason = ""
    @State private var pending = ApprovalChoice.session
    @State private var isConfirming = false
    @FocusState private var isReasonFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.requestDeadline) private var deadline

    private var isExpired: Bool {
        deadline?.isExpired == true
    }

    var body: some View {
        if isDenying {
            denyForm
        } else {
            ViewThatFits {
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: ApprovalMetrics.buttonGap) { row }
                }
                VStack(spacing: 8) { stackedRow }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            #if os(iOS)
            .buttonSizing(.flexible)
            #endif
        }
    }

    private var offersMore: Bool {
        mode == .allow && (request.offers(.session) || request.offers(.always))
    }

    @ViewBuilder
    private var row: some View {
        if offersMore { more }
        #if os(macOS)
        Spacer(minLength: 0)
        #endif
        deny
        primary
    }

    @ViewBuilder
    private var stackedRow: some View {
        primary
        if offersMore { more }
        deny
    }

    private var primary: some View {
        Group { primaryButton }
            .disabled(isExpired)
    }

    @ViewBuilder
    private var primaryButton: some View {
        switch mode {
        case .allow:
            Button(request.subject == .command ? "Allow Once" : "Allow") { respond(.once, nil) }
                .buttonStyle(.borderedProminent)
                .frame(minWidth: Self.minimumWidth)
        case .review:
            Button("Review\u{2026}", action: review)
                .buttonStyle(.borderedProminent)
                .frame(minWidth: Self.minimumWidth)
        case .denyOnly:
            EmptyView()
        }
    }

    private static let minimumWidth: CGFloat? = {
        #if os(iOS)
        nil
        #else
        92
        #endif
    }()

    private var deny: some View {
        Button("Deny") {
            guard asksDenyReason, request.subject.isSandbox else { return respond(.deny, nil) }
            isDenying = true
            isReasonFocused = true
        }
        .tint(.primary)
        .frame(minWidth: Self.minimumWidth)
    }

    private var more: some View {
        Menu {
            if request.offers(.session) { Button("Allow for Session") { confirm(.session) } }
            if request.offers(.always) { Button("Always Allow") { confirm(.always) } }
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: ApprovalMetrics.moreLabel, height: ApprovalMetrics.moreLabel)
                .accessibilityLabel("More Choices")
        }
        .disabled(isExpired)
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonBorderShape(.circle)
        .fixedSize()
        .confirmationDialog(pending == .session ? "Allow for Session?" : "Always Allow?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button(pending == .session ? "Allow for Session" : "Always Allow") { respond(pending, nil) }
        } message: {
            Text("\(pending == .session ? String(localized: "Hermes can allow matching requests for the rest of this session.") : String(localized: "Hermes can allow matching requests in future sessions."))\n\n\(content.proposal ?? "")")
        }
    }

    private func confirm(_ choice: ApprovalChoice) {
        pending = choice
        isConfirming = true
    }

    private var denyForm: some View {
        VStack(spacing: 8) {
            TextField("Tell Hermes why (optional)", text: $reason, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...3)
                .focused($isReasonFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.fill.tertiary, in: .rect(cornerRadius: 12))
            HStack(spacing: 8) {
                Button("Cancel") {
                    isDenying = false
                    reason = ""
                }
                Button("Deny") { respond(.deny, reason) }
                    .tint(.primary)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            #if os(iOS)
            .buttonSizing(.flexible)
            #endif
        }
    }
}
