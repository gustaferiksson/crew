import SwiftUI

nonisolated enum ApprovalChoice: String, Codable, Sendable, CaseIterable {
    case once, session, always, deny
}

nonisolated struct ApprovalRequest: Identifiable, Sendable, Equatable {
    let id: String
    let command: String
    let description: String
    let toolName: String?
    let choices: [ApprovalChoice]
    var requester: String?
    var requestID: String?
    var subject = ApprovalSubject.command
    var risk: String?
    var send: SendApproval?

    var isPayment: Bool {
        command.hasPrefix(paymentCommandPrefix)
    }

    func offers(_ choice: ApprovalChoice) -> Bool {
        if send != nil || SendApproval.gate(of: command) != nil { return choice == .once || choice == .deny }
        if choice == .once || choice == .deny { return true }
        guard choices.contains(choice) else { return false }
        return subject == .command || (choice == .always && subject != .other)
    }
}

nonisolated enum ApprovalSubject: Sendable, Equatable {
    case command
    case folder(path: String, readWrite: Bool?)
    case site(name: String, host: String?)
    case other

    var title: String? {
        switch self {
        case .command: nil
        case .folder: String(localized: "Allow folder access")
        case .site: String(localized: "Allow site access")
        case .other: String(localized: "Permission needed")
        }
    }

    var target: String? {
        switch self {
        case .folder(let path, _): path
        case .site(let name, _): name
        case .command, .other: nil
        }
    }

    var access: String? {
        guard case .folder(_, let readWrite?) = self else { return nil }
        return readWrite ? String(localized: "Read and write") : String(localized: "Read only")
    }

    var host: String? {
        guard case .site(_, let host) = self else { return nil }
        return host
    }

    var isSandbox: Bool {
        target != nil
    }
}

nonisolated struct ApprovalAnswer: Encodable, Sendable {
    let choice: String
    let reason: String?

    init(_ choice: ApprovalChoice, reason: String? = nil) {
        let trimmed = String((reason ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        self.choice = choice.rawValue
        self.reason = choice == .deny && !trimmed.isEmpty ? trimmed : nil
    }
}

nonisolated private let recommendedSuffix = "(recommended)"

nonisolated struct QuestionRequest: Identifiable, Sendable, Equatable {
    struct Question: Identifiable, Sendable, Equatable {
        let id: String
        let text: String
        let choices: [String]
        let recommended: Int?
        let isMultiSelect: Bool

        init(id: String, text: String, choices: [String], isMultiSelect: Bool = false) {
            var trimmed = choices.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            let recommended = trimmed.firstIndex { $0.lowercased().hasSuffix(recommendedSuffix) }
            if let recommended {
                trimmed[recommended] = String(trimmed[recommended].dropLast(recommendedSuffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            self.id = id
            self.text = text
            self.choices = trimmed
            self.recommended = recommended
            self.isMultiSelect = isMultiSelect && !choices.isEmpty
        }

        func answer(in progress: QuestionProgress) -> String? {
            if choices.isEmpty {
                let text = (progress.texts[id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? nil : text
            }
            let picked = (progress.picks[id] ?? []).sorted().map { choices[$0] }
            guard isMultiSelect else { return picked.first }
            let encoder = JSONEncoder()
            encoder.outputFormatting = .withoutEscapingSlashes
            return picked.isEmpty ? "" : (try? encoder.encode(picked)).map { String(decoding: $0, as: UTF8.self) }
        }
    }

    let id: String
    let questions: [Question]

    func answers(_ progress: QuestionProgress) -> [String: String]? {
        var answers: [String: String] = [:]
        for question in questions {
            guard let answer = question.answer(in: progress) else { return nil }
            answers[question.id] = answer
        }
        return answers
    }
}

nonisolated struct QuestionProgress: Equatable, Sendable {
    var step = 0
    var picks: [String: Set<Int>] = [:]
    var texts: [String: String] = [:]
}

nonisolated enum PendingRequest: Identifiable, Sendable, Equatable {
    case approval(ApprovalRequest)
    case question(QuestionRequest)

    var id: String {
        switch self {
        case .approval(let request): request.id
        case .question(let request): request.id
        }
    }

    var isPayment: Bool {
        guard case .approval(let request) = self else { return false }
        return request.isPayment
    }

    func showingSend(in servers: Set<String>) -> PendingRequest {
        guard case .approval(var request) = self, let send = SendApproval(command: request.command, servers: servers) else { return self }
        request.send = send
        return .approval(request)
    }
}

struct ApprovalCard: View {
    let request: ApprovalRequest
    let botName: String
    var asksDenyReason = true
    let respond: (ApprovalChoice, String?) -> Void

    @State private var showsFullText = false
    @State private var showsDetails: Bool
    @State private var isDenying = false
    @State private var reason = ""
    @FocusState private var isReasonFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    init(request: ApprovalRequest, botName: String, asksDenyReason: Bool = true, showsDetails: Bool = false, respond: @escaping (ApprovalChoice, String?) -> Void) {
        self.request = request
        self.botName = botName
        self.asksDenyReason = asksDenyReason
        self.respond = respond
        _showsDetails = State(initialValue: showsDetails)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .symbolRenderingMode(.multicolor)
                #if os(iOS)
                .fixedSize(horizontal: false, vertical: true)
                #endif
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
            if isDenying {
                denyForm
                    .layoutPriority(2)
            } else {
                buttons
                    .layoutPriority(2)
            }
        }
        .padding(16)
        .background { Color.clear.glassEffect(in: .rect(cornerRadius: 28)) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    private var content: ApprovalContent {
        ApprovalContent(command: request.command, description: request.description)
    }

    private var title: String {
        let name = request.requester ?? botName
        if let title = request.subject.title { return title }
        if let gate = content.gate, let action = content.action {
            return String(localized: "Allow \(name) to \(action) in \(connectionLooks[gate.server]?.title ?? gate.server.capitalized)?")
        }
        return content.code == nil ? String(localized: "\(name) needs your approval") : String(localized: "\(name) wants to run a command")
    }

    private var symbol: String {
        if case .folder = request.subject { return "folder.fill" }
        if case .site = request.subject { return "globe" }
        return "exclamationmark.shield.fill"
    }

    private var shownText: String {
        request.subject.target ?? content.code ?? ""
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            if content.isCutShort {
                Label("Preview cut short by Hermes", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
            }
            if let headline = content.headline {
                Text(headline)
                    .font(.title3.weight(.semibold))
            }
            if !shownText.isEmpty {
                Text(shownText)
                    .font(.footnote.monospaced())
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 4)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.fill.tertiary, in: .rect(cornerRadius: 12))
            }
            if let secondary = request.subject.access ?? request.subject.host {
                Text(secondary)
                    .font(.footnote.weight(.medium))
            }
            if let risk = request.risk {
                Text(risk)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let summary = content.summary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if request.subject == .other {
                Text("Hermes asked for something Crew can't show. Deny it unless you expect it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !content.rows.isEmpty || !content.details.isEmpty || content.rawArguments?.isEmpty == false {
                argumentRows
            }
            if request.subject.isSandbox {
                Text(request.offers(.always) ? "Allow lasts until the sandbox is switched off. Always Allow saves a rule for every chat." : "Allow lasts until the sandbox is switched off.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var argumentRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !content.rows.isEmpty || showsDetails || content.rawArguments?.isEmpty == false {
                VStack(alignment: .leading, spacing: 10) {
                    if content.isChange {
                        Text("Changes")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(content.rows, id: \.label) { row in
                        ApprovalArgumentRow(row: row)
                    }
                    if showsDetails {
                        ForEach(content.details, id: \.label) { row in
                            ApprovalArgumentRow(row: row)
                        }
                    }
                    if let raw = content.rawArguments, !raw.isEmpty {
                        CappedText(text: raw, font: .footnote.monospaced(), isExpanded: $showsFullText)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.fill.tertiary, in: .rect(cornerRadius: 12))
            }
            if !content.details.isEmpty {
                Button(showsDetails ? "Hide Details" : "Show Details") { showsDetails.toggle() }
                    .font(.footnote)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
            }
        }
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
            Grid(horizontalSpacing: 8) {
                GridRow {
                    Button("Cancel") {
                        isDenying = false
                        reason = ""
                    }
                    Button(role: .destructive) {
                        respond(.deny, reason)
                    } label: {
                        Text("Deny")
                            .foregroundStyle(.red)
                    }
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .buttonSizing(.flexible)
        }
    }

    private var buttons: some View {
        ViewThatFits {
            HStack(spacing: 8) { buttonRow }
            VStack(spacing: 8) { buttonRow }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .buttonSizing(.flexible)
    }

    @ViewBuilder
    private var buttonRow: some View {
        button(.deny)
        if request.offers(.session) || request.offers(.always) {
            Menu {
                if request.offers(.session) { button(.session) }
                if request.offers(.always) { button(.always) }
            } label: {
                Image(systemName: "ellipsis")
                    .accessibilityLabel("More Choices")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        button(.once)
    }

    @ViewBuilder
    private func button(_ choice: ApprovalChoice) -> some View {
        if choice == .deny {
            Button(role: .destructive) {
                guard asksDenyReason, request.subject.isSandbox else { return respond(.deny, nil) }
                isDenying = true
                isReasonFocused = true
            } label: {
                Text("Deny")
                    .foregroundStyle(.red)
            }
        } else if choice == .once {
            Button(request.subject == .command ? "Allow Once" : "Allow") { respond(.once, nil) }
                .buttonStyle(.borderedProminent)
        } else {
            Button(choice == .session ? "Allow for Session" : "Always Allow") { respond(choice, nil) }
        }
    }
}

struct QuestionCard: View {
    let request: QuestionRequest
    let botName: String
    let answer: ([String: String]) -> Void

    @State private var progress: QuestionProgress
    @State private var isForward = true
    @State private var autoAdvance: Task<Void, Never>?
    @AccessibilityFocusState private var isQuestionFocused: Bool
    @FocusState private var isFieldFocused: Bool
    @FocusState private var isCardFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlOn
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    init(request: QuestionRequest, botName: String, progress: QuestionProgress = QuestionProgress(), answer: @escaping ([String: String]) -> Void) {
        self.request = request
        self.botName = botName
        self.answer = answer
        _progress = State(initialValue: progress)
    }

    private var question: QuestionRequest.Question? {
        request.questions.indices.contains(progress.step) ? request.questions[progress.step] : nil
    }

    private var isLastStep: Bool {
        progress.step >= request.questions.count - 1
    }

    private var canAdvance: Bool {
        isLastStep ? request.answers(progress) != nil : question?.answer(in: progress) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Label("\(botName) has a question", systemImage: "questionmark.bubble.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
                Spacer(minLength: 0)
                if request.questions.count > 1 {
                    Text("\(progress.step + 1) of \(request.questions.count)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText(countsDown: !isForward))
                        .accessibilityLabel("Question \(progress.step + 1) of \(request.questions.count)")
                }
            }
            if let question {
                ZStack(alignment: .topLeading) {
                    page(question)
                        .id(question.id)
                        .transition(reducesMotion ? .opacity : .push(from: isForward ? .trailing : .leading))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .mask { Rectangle().padding(.vertical, -16) }
            }
            HStack(spacing: 8) {
                Button("Skip") { answer([:]) }
                    .buttonStyle(.bordered)
                if progress.step > 0 {
                    Button("Back") { move(by: -1) }
                        .buttonStyle(.bordered)
                }
                Button(isLastStep ? "Send" : "Next", action: advance)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canAdvance)
            }
            .buttonBorderShape(.capsule)
            .buttonSizing(.flexible)
        }
        .padding(16)
        .background { Color.clear.glassEffect(in: .rect(cornerRadius: 28)) }
        .animation(.smooth, value: progress.step)
        #if os(macOS)
        .focusable()
        .focusEffectDisabled()
        .focused($isCardFocused)
        .onKeyPress(.return, phases: .down, action: advance(on:))
        #endif
        .onChange(of: progress.step) {
            focusStep()
            isQuestionFocused = true
        }
    }

    private func page(_ question: QuestionRequest.Question) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question.text)
                .accessibilityLabel(request.questions.count > 1 ? "Question \(progress.step + 1) of \(request.questions.count). \(question.text)" : question.text)
                .accessibilityFocused($isQuestionFocused)
            if question.choices.isEmpty {
                TextField("Your answer", text: Binding { progress.texts[question.id] ?? "" } set: { progress.texts[question.id] = $0 }, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($isFieldFocused)
                    .onKeyPress(.return, phases: .down, action: advance(on:))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.fill.tertiary, in: .rect(cornerRadius: 12))
            } else {
                ForEach(question.choices.indices, id: \.self) { index in
                    choice(index, of: question)
                }
            }
        }
    }

    private func choice(_ index: Int, of question: QuestionRequest.Question) -> some View {
        let isPicked = progress.picks[question.id, default: []].contains(index)
        let indicator = question.isMultiSelect ? "square" : "circle"
        return Button {
            pick(index, of: question)
        } label: {
            HStack(spacing: 8) {
                Label(question.choices[index], systemImage: isPicked ? "checkmark.\(indicator).fill" : indicator)
                    .foregroundStyle(isPicked ? Color.accentColor : Color.primary)
                Spacer(minLength: 0)
                if question.recommended == index {
                    Text("Recommended")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.fill.tertiary, in: .capsule)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .tint(isPicked ? .accentColor : .secondary)
        .buttonBorderShape(.roundedRectangle(radius: 12))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    private func pick(_ index: Int, of question: QuestionRequest.Question) {
        isCardFocused = true
        if question.isMultiSelect {
            progress.picks[question.id, default: []].formSymmetricDifference([index])
            return
        }
        progress.picks[question.id] = [index]
        guard !isLastStep, !isVoiceOverOn, !isSwitchControlOn else { return }
        autoAdvance?.cancel()
        autoAdvance = Task {
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled else { return }
            move(by: 1)
        }
    }

    private func advance() {
        guard canAdvance else { return }
        guard isLastStep else { return move(by: 1) }
        if let answers = request.answers(progress) { answer(answers) }
    }

    private func advance(on press: KeyPress) -> KeyPress.Result {
        guard !press.modifiers.contains(.shift), canAdvance else { return .ignored }
        advance()
        return .handled
    }

    private func move(by offset: Int) {
        autoAdvance?.cancel()
        isForward = offset > 0
        progress.step += offset
    }

    private func focusStep() {
        let isText = question?.choices.isEmpty == true
        isFieldFocused = isText
        #if os(macOS)
        isCardFocused = !isText
        #endif
    }
}
