import SwiftUI
import UniformTypeIdentifiers

enum ChatFixture {
    case conversation, history, earlierLoading, earlierFailed, timestamps, workLog, workLogTools, question, questions, questionsSnacks, questionLong, questionExpired, offline, attachments, dictation, mentions, slash, slashOutput, agentMessage, agentMessageGroup, routine, deliveryFailure, limitFailure, a2ui, a2uiCards, a2uiForm, a2uiTable, a2uiTableExpanded, a2uiChart, a2uiComponents, a2uiMap, a2uiCarousel, a2uiCarouselStates, a2uiPinned, a2uiPinnedSheet, a2uiExpanded, a2uiProducts, a2uiUpdates, a2uiStreaming, a2uiTableStreaming, a2uiServings, a2uiServingsScaled, a2uiSaved, a2uiTimer, a2uiShopping, reactions, markdownTable, markdownTableWide
    case composerLine, composerLines, composerRunning, composerRunningText, steer, steerTaken, waiting, busyElsewhere, subagentWorking, teammateWaits, teammateWaitsFailed
    case payment, paymentHolding, paymentApproved, paymentLoading, paymentFailed, paymentUnverified, paymentPunycode, paymentCountdown, paymentNotice, paymentOffer, paymentOfferHistory, paymentReceipts
    case approvalFolder, approvalSite, approvalUnknown, approvalSend, approvalSendLong, approvalSendCut, approvalMcp, approvalOther, approvalRename, approvalCreate, approvalUpdate, approvalSQL, approvalCommand, approvalOpaque, approvalDetails

    var isLive: Bool {
        [.mentions, .composerLine, .composerLines, .composerRunning, .composerRunningText, .steer, .steerTaken].contains(self)
    }

    var presentation: ChatPresentation {
        if self == .history { return ChatPresentation(scrollTarget: "t1") }
        if self == .a2ui { return ChatPresentation(scrollTarget: "a1") }
        if self == .a2uiCards { return ChatPresentation(scrollTarget: "a2") }
        if self == .a2uiForm { return ChatPresentation(scrollTarget: "a6") }
        if self == .a2uiTable { return ChatPresentation(scrollTarget: "a5") }
        if self == .a2uiTableExpanded { return ChatPresentation(expandedCards: ["party-list"]) }
        if self == .a2uiPinnedSheet { return ChatPresentation(showsPinnedCard: true) }
        if self == .a2uiChart { return ChatPresentation(scrollTarget: "a4") }
        if self == .a2uiMap { return ChatPresentation(scrollTarget: "a7") }
        if self == .a2uiComponents { return ChatPresentation(scrollTarget: "a11") }
        if self == .a2uiCarouselStates { return ChatPresentation(scrollTarget: "a9") }
        if self == .a2uiUpdates { return ChatPresentation(scrollTarget: "u1") }
        if [.a2uiServings, .a2uiServingsScaled].contains(self) { return ChatPresentation(expandedCards: ["pancakes"]) }
        if self == .a2uiSaved { return ChatPresentation(expandedCards: ["kottbullar-for-four"]) }
        if self == .a2uiTimer { return ChatPresentation(expandedCards: ["pancakes"]) }
        if self == .a2uiShopping { return ChatPresentation(expandedCards: ["taco-shopping-list"]) }
        if self == .a2uiExpanded { return ChatPresentation(expandedCards: ["brown-slippers-picks"], scrollTarget: "a8") }
        if self == .timestamps { return ChatPresentation(revealsTimestamps: true, scrollTarget: "t2") }
        if self == .workLog { return ChatPresentation(expandedTurns: ["t4"], expandedWork: ["t4-w0", "t4-w2"], scrollTarget: "t4") }
        if self == .workLogTools { return ChatPresentation(expandedTurns: ["t9"], scrollTarget: "t9") }
        if self == .attachments {
            return ChatPresentation(attachments: [
                Attachment(kind: .image, name: "Trailhead.png", data: Self.samplePhoto),
                Attachment(kind: .file, name: "Lofoten itinerary.pdf"),
            ])
        }
        if self == .mentions { return ChatPresentation(draft: "Loop in @ada and @sc") }
        if self == .slash { return ChatPresentation(draft: "/re") }
        if self == .composerLine { return ChatPresentation(draft: "Sounds good, book the 07:10") }
        if self == .composerLines { return ChatPresentation(draft: "Sounds good. Book the 07:10 SAS flight on Friday, window seat if there is one, and put the confirmation in the trip notes so Chef can plan the meals around it.") }
        if self == .approvalDetails { return ChatPresentation(showsApprovalDetails: true) }
        if self == .composerRunningText { return ChatPresentation(draft: "Use the staging context, not prod") }
        if self == .agentMessage { return ChatPresentation(expandedTurns: ["m1", "m2"], expandedWork: ["m1-w0"]) }
        if self == .deliveryFailure { return ChatPresentation(expandedTurns: ["t7"], expandedWork: ["t7-w0"]) }
        if self == .paymentHolding { return ChatPresentation(holdProgress: 0.55) }
        if self == .questionsSnacks { return ChatPresentation(questionProgress: QuestionProgress(step: 1, picks: ["q0": [0], "q1": [0, 2]])) }
        if self == .questionLong { return ChatPresentation(questionProgress: QuestionProgress(picks: ["repeat": [0]])) }
        if self == .dictation {
            let levels = (0..<Dictation.levelCount).map { 0.25 + 0.6 * abs(sin(Double($0) * 0.7)) * Double($0 % 5 + 1) / 5 }
            return ChatPresentation(dictation: Dictation(fixture: levels, startedAt: .now.addingTimeInterval(-7)))
        }
        return ChatPresentation()
    }

    var request: PendingRequest? {
        if self == .conversation {
            return .approval(ApprovalRequest(
                id: "srq-1a2b3c4d5e6f",
                command: "kubectl --context staging apply -f deploy/staging/crew-api.yaml",
                description: "Applies the new API deployment to the staging cluster.",
                toolName: "terminal",
                choices: [.once, .session, .always, .deny]
            ))
        }
        if let paymentRequest { return paymentRequest }
        if self == .approvalFolder {
            return .approval(ApprovalRequest(
                id: "srq-3d0a5e7c1b44", command: "", description: "The agent wants to read and write a folder outside its sandbox.", toolName: nil,
                choices: [.once, .always, .deny], subject: .folder(path: "/Users/crew-test/Documents/Trips", readWrite: true),
                risk: "The agent can change or delete files in this folder."
            ))
        }
        if self == .approvalSite {
            return .approval(ApprovalRequest(
                id: "srq-6e2b9f1a8c05", command: "", description: "The agent wants to reach a site outside its sandbox.", toolName: nil,
                choices: [.once, .always, .deny], subject: .site(name: "Open-Meteo weather", host: "api.open-meteo.com"), risk: "The agent can send data to this site."
            ))
        }
        if self == .approvalUnknown {
            return .approval(ApprovalRequest(id: "srq-9b0e3d5a7c18", command: "", description: "", toolName: nil, choices: [.once, .session, .always, .deny], subject: .other))
        }
        if [.approvalSend, .approvalSendLong, .approvalSendCut].contains(self) {
            return Self.sendApproval(self)
        }
        if self == .approvalMcp {
            return Self.mcpApproval()
        }
        if self == .approvalOther {
            return Self.otherApproval()
        }
        if let request = Self.eventApproval(self) {
            return request
        }
        if self == .question {
            return .question(QuestionRequest(id: "srq-9f8e7d6c5b4a", questions: [
                .init(id: "env", text: "Which environment should I deploy to?", choices: ["Staging", "Production", "Both, staging first"]),
            ], endsAt: .now.addingTimeInterval(80)))
        }
        if self == .questionExpired {
            return .question(QuestionRequest(id: "srq-2b4d6f8a0c1e", questions: [
                .init(id: "env", text: "Which environment should I deploy to?", choices: ["Staging", "Production", "Both, staging first"]),
            ], endsAt: .now.addingTimeInterval(-30)))
        }
        if self == .questionLong {
            return .question(QuestionRequest(id: "srq-7c6b5a4f3e2d", questions: [
                .init(id: "repeat", text: "Should I repeat the same 499 kr test checkout at Crew test shop, with reason \u{201C}payment flow test\u{201D}?", choices: ["Repeat the same test purchase (Recommended)", "Use different purchase details"]),
            ]))
        }
        if self == .questions || self == .questionsSnacks {
            return .question(QuestionRequest(id: "srq-5d4c3b2a1f0e", questions: [
                .init(id: "q0", text: "Where would you spend a free afternoon?", choices: ["By the lake (Recommended)", "In a bookshop", "On a long bike ride", "At home with a film"]),
                .init(id: "q1", text: "Which snacks would you bring? Select as many as you like.", choices: ["Cinnamon buns (Recommended)", "Crisps", "Fresh fruit", "Chocolate"], isMultiSelect: true),
                .init(id: "q2", text: "What would you name a robot that waters your plants?", choices: []),
            ]))
        }
        return nil
    }

    var transcript: Transcript {
        let now = Date.now
        let turns = [greeting(now.addingTimeInterval(-26 * 3600)), packing(now.addingTimeInterval(-3 * 3600)), notes(now.addingTimeInterval(-2.8 * 3600)), ciFix(now.addingTimeInterval(-25 * 60))]
        if self == .composerLine {
            guard UserDefaults.standard.string(forKey: "historyFile") == nil else { return Transcript() }
            let earlier = (0..<UserDefaults.standard.integer(forKey: "earlierTurns")).map { index in
                var turn = [packing, notes, ciFix][index % 3](now.addingTimeInterval(-30 * 3600 - Double(index) * 600))
                turn.id = "e\(index)"
                return turn
            }
            return Transcript(turns: earlier.reversed() + turns)
        }
        if [.offline, .history, .dictation, .composerLines].contains(self) { return Transcript(turns: turns) }
        if [.earlierLoading, .earlierFailed].contains(self) { return Transcript(turns: [turns[0]]) }
        if self == .a2uiUpdates { return Transcript(turns: Self.a2uiUpdateTurns(now)) }
        if [.a2uiServings, .a2uiServingsScaled].contains(self) { return Transcript(turns: Self.a2uiServingsTurns(now, servings: self == .a2uiServings ? 4 : 3)) }
        if self == .a2uiStreaming { return Transcript(turns: Self.a2uiStreamingTurns(now)) }
        if self == .a2uiTableStreaming { return Transcript(turns: Self.a2uiTableStreamingTurns(now)) }
        if self == .markdownTableWide { return Transcript(turns: Self.markdownTableWideTurns(now)) }
        if [.reactions, .markdownTable].contains(self) { return Self.recordedRows().map { Transcript(history: $0).visible } ?? Transcript() }
        if self == .a2uiSaved { return Self.recordedRows().map { Transcript(history: $0) } ?? Transcript() }
        if self == .a2uiTimer { return Transcript(turns: Self.a2uiTimerTurns(now)) }
        if self == .a2uiShopping { return Transcript(turns: Self.a2uiShoppingTurns(now)) }
        if self == .a2uiProducts { return Transcript(turns: Self.productTurns(now, count: max(UserDefaults.standard.integer(forKey: "productTurns"), 1))) }
        if self == .a2uiTableExpanded { return Transcript(turns: Self.a2uiTurns(now).filter { $0.id == "a10" }) }
        if [.a2ui, .a2uiCards, .a2uiForm, .a2uiTable, .a2uiChart, .a2uiComponents, .a2uiMap, .a2uiCarousel, .a2uiCarouselStates, .a2uiPinned, .a2uiPinnedSheet, .a2uiExpanded].contains(self) { return Transcript(turns: Self.a2uiTurns(now)) }
        if self == .paymentReceipts { return Transcript(turns: Self.receiptTurns(now)) }
        if self == .paymentOffer {
            let offer = #"{"error": "{\"success\": false, \"error_type\": \"crew_no_shop_card\", \"crew_payment\": {\"missing_shop\": \"https://www.zalando.de\"}, \"error\": \"There is no card for https://www.zalando.de.\"}"}"#
            var turns = Self.shoppingTurns(now, fill: offer)
            turns[1].reply = "I have no card for that shop yet. Add it in Crew?"
            return Transcript(turns: turns)
        }
        if self == .paymentOfferHistory { return Self.storedOfferTranscript(now) }
        if self == .paymentNotice {
            var turns = Self.shoppingTurns(now, fill: #"{"success": false, "error_type": "payment_declined", "crew_payment": {"request_id": "x", "state": "expired", "fill": null, "fill_error": null}}"#)
            turns[1].reply = "Nobody answered within 5 minutes, so the payment request expired. Tell me when you want to try again."
            return Transcript(turns: turns)
        }
        if isPayment { return Transcript(turns: Self.shoppingTurns(now, fill: nil)) }
        if self == .steer {
            var transcript = Transcript(turns: turns + [deploy(now.addingTimeInterval(-48))])
            transcript.wait(Prompt(text: "Use the staging context, not prod", sentAt: now.addingTimeInterval(-20)), as: .steer, id: "s1")
            transcript.wait(Prompt(text: "Then post the rollout in #deploys", sentAt: now.addingTimeInterval(-10)), as: .queued, id: "q1")
            return transcript
        }
        if self == .steerTaken {
            var transcript = Transcript(turns: turns + [deploy(now.addingTimeInterval(-48))])
            transcript.wait(Prompt(text: "Use the staging context, not prod", sentAt: now.addingTimeInterval(-20)), as: .steer, id: "s1")
            transcript.apply(.toolComplete(id: "t5-w2", duration: 4, summary: nil, result: #"{"exit_code": 0}"#), at: now.addingTimeInterval(-16))
            transcript.takeSteers(at: now.addingTimeInterval(-16))
            transcript.apply(.toolStart(id: "t5-w3", name: "terminal", context: "kubectl config current-context", arguments: "{}"), at: now.addingTimeInterval(-15))
            transcript.apply(.toolComplete(id: "t5-w3", duration: 1, summary: nil, result: #"{"output": "staging", "exit_code": 0}"#), at: now.addingTimeInterval(-14))
            transcript.apply(.messageDelta("Good call. The current context is staging, so nothing touched prod. Checking the rollout now."), at: now.addingTimeInterval(-13))
            transcript.apply(.toolStart(id: "t6", name: "terminal", context: "kubectl --context staging rollout status deploy/crew-api", arguments: "{}"), at: now.addingTimeInterval(-12))
            return transcript
        }
        if self == .workLogTools { return Transcript(turns: turns + [browse(now.addingTimeInterval(-40))]) }
        if self == .busyElsewhere {
            var transcript = Transcript(turns: turns + [Turn(id: Turn.busyElsewhereID, status: .streaming, startedAt: now.addingTimeInterval(-40))])
            transcript.wait(Prompt(text: "Did Emil get back to you?", sentAt: now.addingTimeInterval(-8)), as: .queued, id: "q1")
            return transcript
        }
        if self == .subagentWorking {
            let goal = WorkItem(id: "sa-0", kind: .note("Double-check whether there are independent tests for the new retry logic"), startedAt: now.addingTimeInterval(-40))
            return Transcript(turns: turns + [Turn(id: Turn.subagentsID, work: [goal], status: .streaming, startedAt: now.addingTimeInterval(-40))])
        }
        if self == .waiting { return Transcript(turns: turns + [Turn(id: "t6", prompt: Prompt(text: "How many files are in your working directory?", sentAt: now.addingTimeInterval(-3)), status: .streaming, startedAt: now.addingTimeInterval(-3))]) }
        if self == .attachments { return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), receipt(now.addingTimeInterval(-6 * 60)), screenshot(now.addingTimeInterval(-2 * 60))]) }
        if self == .mentions {
            let reply = Turn(id: "t8", agentMessage: AgentMessage("Message from 🤖 Scout (@scout): Found three options under 2 000 kr: SAS on Friday at 07:10, Norwegian on Saturday at 09:45, and Widerøe via Bodø."), status: .complete, startedAt: now.addingTimeInterval(-4 * 60))
            let earlier = (0..<UserDefaults.standard.integer(forKey: "mentionTurns")).flatMap { index in
                let start = now.addingTimeInterval(-26 * 3600 + Double(index) * 60)
                var ask = handoff(start)
                ask.id = "p\(index)"
                ask.work[0].id = "p\(index)-w0"
                return [ask, Turn(id: "r\(index)", agentMessage: reply.agentMessage, status: .complete, startedAt: start.addingTimeInterval(30))]
            }
            return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600))] + earlier + [handoff(now.addingTimeInterval(-6 * 60)), reply])
        }
        if self == .limitFailure {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            let surface = #"{"layer":"billing","code":"usage_window","retryable":true,"provider":"nous","provider_label":"Nous Portal","usage_limit":{"limit_name":"daily","resets_at_ms":\#(Int(now.addingTimeInterval(3 * 3600).timeIntervalSince1970 * 1000)),"suggestions":[{"model":"anthropic/claude-haiku-4.5","label":"Claude Haiku 4.5","note":"included","provider":"nous"}]}}"#
            let failed = Turn(id: "t8", prompt: Prompt(text: "Draft the Q3 board update from the notes in my Drive.", sentAt: now.addingTimeInterval(-60)), status: .error, startedAt: now.addingTimeInterval(-60), finishedAt: now.addingTimeInterval(-58), failure: "HTTP 429: usage window exhausted", limit: LimitFailure(try? decoder.decode(LimitFailure.Surface.self, from: Data(surface.utf8))))
            return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), failed])
        }
        if self == .deliveryFailure {
            let notice = #"[IMPORTANT: Background process proc_7f3a exited (exit code 1).\#nCommand: /opt/hermes/.venv/bin/python /opt/hermes/tools/bot_mode_dm.py --run-delivery query-file /tmp/dm\#nOutput:\#n{"error": "Scout's Bot Chat is open on another surface right now.", "reason": "target_busy", "status": "failed"}\#n]"#
            let followUp = Turn(id: "t8", delivery: "proc_7f3a", deliveryFailure: DeliveryFailure(notice: notice), reply: "Scout is busy in another chat right now, so the flight request didn't reach it.", status: .complete, startedAt: now.addingTimeInterval(-4 * 60), finishedAt: now.addingTimeInterval(-4 * 60 + 3))
            return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), handoff(now.addingTimeInterval(-6 * 60)), followUp]).visible
        }
        if self == .agentMessageGroup { return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), message("m1", "Which hotel did you pick in Svolvær?", reply: "The Rorbu by the harbour.", at: now.addingTimeInterval(-30 * 60)), message("m2", "Can you add the Lofoten ferry to the trip notes?", reply: "Added the 08:15 ferry to the trip notes.", at: now.addingTimeInterval(-20 * 60)), message("m3", "Anything else I should pack?", reply: "Warm layers and a rain shell.", at: now.addingTimeInterval(-5 * 60))]).visible }
        if self == .agentMessage { return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), message("m1", "Flights for Saturday are booked.", reply: "Thanks, Scout!", result: #"{"reason": "runtime_offline", "error": "Scout is offline."}"#, at: now.addingTimeInterval(-40 * 60)), message("m2", "Can you add the Lofoten ferry to the trip notes?", reply: "Added the 08:15 ferry to the trip notes.", at: now.addingTimeInterval(-5 * 60))]).visible }
        if self == .slashOutput {
            var transcript = Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600))])
            transcript.beginCommand("/status", id: "c1", at: now.addingTimeInterval(-6 * 60))
            transcript.finishCommand("c1", output: "Hermes TUI Status\n\nSession ID: 20261017_102454_92b952\nPath: ~/profiles/atlas\nTitle: Bot Chat\nModel: gpt-6.1-sol (openai-codex)\nCreated: 2026-10-17 10:25\nLast Activity: 2026-10-25 17:41\nTokens: 0\nAgent Running: No", at: now.addingTimeInterval(-6 * 60))
            transcript.beginCommand("/steer", id: "c2", at: now.addingTimeInterval(-5 * 60))
            transcript.finishCommand("c2", output: nil, failure: "usage: /steer <prompt>", at: now.addingTimeInterval(-5 * 60))
            transcript.beginCommand("/undo", id: "c3", at: now.addingTimeInterval(-4 * 60))
            transcript.finishCommand("c3", output: nil, notice: "↶ Undid 1 turn (2 message(s)). Edit and resubmit, or send a new message.", at: now.addingTimeInterval(-4 * 60))
            transcript.turns.append(Turn(id: "t9", prompt: Prompt(text: "/humanizer Rewrite in one short line: The system has been successfully updated.", sentAt: now.addingTimeInterval(-60)), reply: "The system is up to date.", status: .complete, startedAt: now.addingTimeInterval(-60), finishedAt: now.addingTimeInterval(-58)))
            transcript.beginCommand("/compress", id: "c4", at: now)
            return transcript
        }
        if self == .routine {
            let start = now.addingTimeInterval(-5 * 60)
            let brief = "[Cronjob \"[bot:atlas] Morning brief\" output — scheduled job, not the user. Review it, act on anything that needs action, and summarize for the chat.]\n\nTwo new emails."
            let routine = Turn(
                id: "r1", notice: noticeText(kind: "internal_notification", content: brief), hiddenText: brief,
                work: [WorkItem(id: "r1-w0", kind: .tool(ToolCall(name: "skill_view", subject: "email-inbox-triage", arguments: #"{"name": "email-inbox-triage"}"#, status: .success)), startedAt: start.addingTimeInterval(8), duration: 1)],
                reply: "Two items need attention, according to the morning brief:\n\n- Anna wants to move Friday's lunch to 12:30. Does that work for you?\n- Telia's invoice for 412 kr is due October 31.\n\nNo reply, calendar change, or payment has been made.",
                status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(14), isRoutine: true
            )
            return Transcript(turns: [greeting(now.addingTimeInterval(-26 * 3600)), routine]).visible
        }
        return Transcript(turns: turns + [deploy(now.addingTimeInterval(-48))])
    }

    private func greeting(_ start: Date) -> Turn {
        Turn(
            id: "t1",
            prompt: Prompt(text: "Hey, are you up?", sentAt: start),
            work: [WorkItem(id: "t1-w0", kind: .thinking("Casual greeting late in the evening. Keep it short and friendly."), startedAt: start.addingTimeInterval(1), duration: 2)],
            reply: "Always. What are we working on tonight?",
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(4)
        )
    }

    private func message(_ id: String, _ text: String, reply: String, result: String = #"{"status": "queued", "process_id": "proc_7f3b"}"#, at start: Date) -> Turn {
        Turn(
            id: id,
            agentMessage: AgentMessage("Message from 🤖 Scout (@scout): \(text)"),
            work: [WorkItem(id: "\(id)-w0", kind: .tool(ToolCall(name: "message_agent", subject: "scout", arguments: #"{"target": "scout", "message": "\#(reply)"}"#, result: result, status: toolStatus(result: result))), startedAt: start.addingTimeInterval(2), duration: 1)],
            reply: reply,
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(4)
        )
    }

    private func packing(_ start: Date) -> Turn {
        Turn(
            id: "t2",
            prompt: Prompt(text: "What should I pack for Lofoten next week? Mostly hiking, maybe one boat trip.", sentAt: start),
            work: [
                WorkItem(id: "t2-w0", kind: .thinking("**Checking the forecast first.** Late October in Lofoten is wet and windy, so layering matters more than warmth alone."), startedAt: start.addingTimeInterval(1), duration: 3),
                WorkItem(id: "t2-w1", kind: .tool(ToolCall(name: "web_search", subject: "Lofoten weather late October", arguments: #"{"query": "Lofoten weather late October"}"#, result: #"{"success": true, "results": 5}"#, outcome: "Found 5 results in 1.4s", status: .success)), startedAt: start.addingTimeInterval(4), duration: 1.4),
            ],
            reply: """
            Expect **4 to 9 °C**, rain most days and strong wind on the ridges. Pack in layers:

            ### Clothing
            1. Base layers
               - Merino top and leggings
               - Two pairs of wool socks
            2. Mid layer: a light fleece or synthetic puffy
            3. Shell: waterproof jacket *and* trousers

            ### Gear
            - Trail shoes with grip; the rock is slick when wet
            - Headlamp, daylight is only about **8 hours**
            - Dry bag for the boat trip

            > Book the boat early; tours thin out after the season ends.
            """,
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(14)
        )
    }

    private func notes(_ start: Date) -> Turn {
        Turn(
            id: "t3",
            prompt: Prompt(text: """
            Here are my raw notes from the planning call, can you turn them into a checklist?
            - flights: OSL to BOO on Thursday, 07:40, then the Widerøe hop to Leknes
            - car: pick up at Leknes airport, ask about winter tyres
            - Friday: Reinebringen if the weather holds, otherwise Kvalvika beach
            - Saturday: boat to Trollfjord, 11:00 from Svolvær, bring the dry bag
            - Sunday: rest day, Henningsvær, maybe the climbing café
            - book the rorbu in Hamnøy for three nights, check if they take card
            - buy groceries in Leknes before driving out, shops close early on Saturday
            - return flight Monday 13:15, leave Hamnøy by 10
            - remember the power bank and the camera charger
            """, sentAt: start),
            work: [WorkItem(id: "t3-w0", kind: .thinking("Group by day, keep the bookings at the top since they are time sensitive."), startedAt: start.addingTimeInterval(1), duration: 2)],
            reply: """
            **Book now**
            - Rorbu in Hamnøy, 3 nights (ask about card payment)
            - Trollfjord boat, Saturday 11:00 from Svolvær

            **Before you go**
            - Power bank, camera charger, dry bag

            Want me to add these to your reminders?
            """,
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(9)
        )
    }

    private func ciFix(_ start: Date) -> Turn {
        let steps: [(WorkItem.Kind, TimeInterval)] = [
            (.thinking("The CI failure is probably in the snapshot or the build step. Start with the latest run log before touching code."), 4),
            (.tool(ToolCall(name: "terminal", subject: "gh run list --limit 3", arguments: #"{"command": "gh run list --limit 3"}"#, result: "X  Build  main  push  3m12s\n✓  Build  main  push  3m40s", status: .success)), 2),
            (.tool(ToolCall(name: "terminal", subject: "gh run view 9921 --log-failed", arguments: #"{"command": "gh run view 9921 --log-failed"}"#, result: "error: 'safeAreaBar(edge:content:)' is only available in iOS 26.0 or newer", status: .success)), 3),
            (.thinking("The runner image still uses the iOS 18 SDK. The fix is to pin the Xcode version in the workflow, not to add availability checks."), 5),
            (.tool(ToolCall(name: "read_file", subject: ".github/workflows/build.yml", arguments: #"{"path": ".github/workflows/build.yml"}"#, result: "runs-on: macos-15\nsteps:\n  - uses: actions/checkout@v4", status: .success)), 1),
            (.tool(ToolCall(name: "search_files", subject: "xcode-version", arguments: #"{"pattern": "xcode-version", "path": "."}"#, result: #"{"matches": []}"#, status: .success)), 1),
            (.tool(ToolCall(name: "web_search", subject: "GitHub Actions macos-26 runner Xcode 27", arguments: #"{"query": "GitHub Actions macos-26 runner Xcode 27"}"#, result: #"{"success": true, "results": 4}"#, outcome: "Found 4 results in 2.1s", status: .success)), 2),
            (.tool(ToolCall(name: "patch", subject: ".github/workflows/build.yml", arguments: #"{"path": ".github/workflows/build.yml", "old": "macos-15", "new": "macos-26"}"#, result: #"{"success": true}"#, status: .success)), 1),
            (.tool(ToolCall(name: "terminal", subject: "./build.sh", arguments: #"{"command": "./build.sh"}"#, result: #"{"exit_code": 1, "error": "xcodegen: command not found"}"#, outcome: "Exited with code 1", status: .error)), 6),
            (.note("XcodeGen isn't installed in this container, installing it before retrying."), 0),
            (.tool(ToolCall(name: "terminal", subject: "brew install xcodegen", arguments: #"{"command": "brew install xcodegen"}"#, result: "==> Pouring xcodegen--2.46.0.arm64_tahoe.bottle.tar.gz", status: .success)), 38),
            (.tool(ToolCall(name: "terminal", subject: "./build.sh", arguments: #"{"command": "./build.sh"}"#, result: "✅ Built .build/Build/Products/Debug/Crew.app", status: .success)), 61),
            (.tool(ToolCall(name: "terminal", subject: "git checkout -b fix/ci-runner", arguments: #"{"command": "git checkout -b fix/ci-runner"}"#, result: "Switched to a new branch 'fix/ci-runner'", status: .success)), 1),
            (.tool(ToolCall(name: "terminal", subject: "git commit -am \"Pin CI to macos-26\"", arguments: #"{"command": "git commit -am \"Pin CI to macos-26\""}"#, result: "[fix/ci-runner 4f2a9c1] Pin CI to macos-26", status: .success)), 1),
            (.tool(ToolCall(name: "terminal", subject: "gh pr create --fill", arguments: #"{"command": "gh pr create --fill"}"#, result: "https://github.com/gustaferiksson/crew/pull/42", status: .success)), 3),
            (.thinking("PR is open. Summarise the cause, the fix and the follow-up about XcodeGen in the image."), 2),
            (.tool(ToolCall(name: "memory", subject: "CI runner needs macos-26 for the 27 SDK", arguments: #"{"action": "add", "content": "CI runner needs macos-26 for the 27 SDK"}"#, result: #"{"success": true}"#, status: .success)), 1),
        ]
        var work: [WorkItem] = []
        for (offset, (kind, duration)) in steps.enumerated() {
            let startedAt = work.last.map { $0.startedAt.addingTimeInterval(($0.duration ?? 0) + 1) } ?? start.addingTimeInterval(2)
            work.append(WorkItem(id: "t4-w\(offset)", kind: kind, startedAt: startedAt, duration: duration))
        }
        return Turn(
            id: "t4",
            prompt: Prompt(text: "CI is red on crew again. Can you fix it and open a PR?", sentAt: start),
            work: work,
            reply: """
            Fixed and opened [PR #42](https://github.com/gustaferiksson/crew/pull/42).

            The runner was still on `macos-15`, which ships the iOS 18 SDK, so every Liquid Glass API failed to resolve. I pinned the workflow to `macos-26`:

            ```yaml
            runs-on: macos-26
            ```

            The local build passes. One follow-up: the image has no XcodeGen, so I added it to the setup step.
            """,
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(160)
        )
    }

    private func receipt(_ start: Date) -> Turn {
        Turn(
            id: "t6",
            prompt: Prompt(text: "Does this receipt match the booking?", sentAt: start, attachments: [
                Attachment(kind: .image, name: "Receipt.png", data: Self.samplePhoto),
                Attachment(kind: .file, name: "Booking confirmation.pdf"),
            ]),
            work: [WorkItem(id: "t6-w0", kind: .tool(ToolCall(name: "vision_analyze", subject: "Receipt.png", arguments: "{}", status: .success)), startedAt: start.addingTimeInterval(2), duration: 3)],
            reply: "Yes. Both show **2 480 kr** for two nights at Reine Rorbuer, 24 to 26 October.",
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(9)
        )
    }

    private func screenshot(_ start: Date) -> Turn {
        let stored = "\(imageOnlyPrompt)\n\n[Image attached at: /opt/data/images/upload_hbv1ik2k.png]\n[screenshot]\n<memory-context>\n[System note: The following is recalled memory context, NOT new user input.]\n\n## Basic Memory Recall\n- **Hermes Session 2026-10-30 0915 aaaaaa**\n</memory-context>"
        return Turn(
            id: "t6b",
            prompt: Prompt(raw: stored, sentAt: start),
            reply: "I see a chat app with an approval dialog waiting for an answer.",
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(12)
        )
    }

    private func browse(_ start: Date) -> Turn {
        let shot = Attachment(kind: .image, name: "shot.png", data: Self.samplePhoto)
        return Turn(
            id: "t9",
            prompt: Prompt(text: "Open the trail map and index the hut guide for the Lofoten trip.", sentAt: start),
            work: [
                WorkItem(id: "t9-w0", kind: .tool(ToolCall(name: "browser_exec", subject: "Open the trail map and take a screenshot", arguments: #"{"code": "goto('https://example.com/trail')"}"#, result: #"{"success": true, "screenshot_path": "/tmp/shot.png"}"#, status: .success, image: shot)), startedAt: start.addingTimeInterval(2), duration: 4),
                WorkItem(id: "t9-w1", kind: .tool(ToolCall(name: "mcp_docs_index", subject: "lofoten-huts.pdf", arguments: #"{"file": "lofoten-huts.pdf"}"#, status: .running, percent: 40, progressMessage: "Indexing page 12 of 30")), startedAt: start.addingTimeInterval(8)),
            ],
            status: .streaming,
            startedAt: start
        )
    }

    private func handoff(_ start: Date) -> Turn {
        Turn(
            id: "t7",
            prompt: Prompt(text: "Can you ask @scout to find flights for the Lofoten trip in March? Two adults, flexible dates, and @ada, please add the booking to my calendar.", sentAt: start),
            work: [WorkItem(id: "t7-w0", kind: .tool(ToolCall(name: "message_agent", subject: "scout", arguments: #"{"target": "scout", "message": "Please find flights to Lofoten in March for two adults, flexible dates."}"#, result: #"{"status": "queued", "process_id": "proc_7f3a"}"#, status: .success)), startedAt: start.addingTimeInterval(2), duration: 1)],
            reply: "Asked Scout to look for flights to Lofoten. The results will show up in Scout's chat.",
            status: .complete,
            startedAt: start,
            finishedAt: start.addingTimeInterval(5)
        )
    }

    static var samplePhoto: Data {
        let renderer = ImageRenderer(content:
            LinearGradient(colors: [.teal, .blue, .indigo], startPoint: .top, endPoint: .bottom)
                .overlay { Image(systemName: "mountain.2.fill").font(.system(size: 72)).foregroundStyle(.white) }
                .frame(width: 320, height: 240)
        )
        renderer.scale = 2
        let output = NSMutableData()
        guard let image = renderer.cgImage,
              let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        else { return Data() }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }

    private func deploy(_ start: Date) -> Turn {
        Turn(
            id: "t5",
            prompt: Prompt(text: "Nice. Deploy it to staging.", sentAt: start),
            work: [
                WorkItem(id: "t5-w0", kind: .thinking("Need the staging context and the manifest path before applying anything."), startedAt: start.addingTimeInterval(1), duration: 3),
                WorkItem(id: "t5-w1", kind: .tool(ToolCall(name: "read_file", subject: "deploy/staging/crew-api.yaml", arguments: #"{"path": "deploy/staging/crew-api.yaml"}"#, result: "apiVersion: apps/v1\nkind: Deployment", status: .success)), startedAt: start.addingTimeInterval(5), duration: 1),
                WorkItem(id: "t5-w2", kind: .tool(ToolCall(name: "terminal", subject: "kubectl --context staging apply -f deploy/staging/crew-api.yaml", arguments: #"{"command": "kubectl --context staging apply -f deploy/staging/crew-api.yaml"}"#, status: .running)), startedAt: start.addingTimeInterval(8)),
            ],
            warnings: self == .conversation ? ["Session compressed 2 times — accuracy may degrade. Consider /new to start fresh."] : [],
            status: .streaming,
            startedAt: start
        )
    }
}

struct ChatFixtureScreen: View {
    let fixture: ChatFixture

    @Environment(BotStore.self) private var bots
    @State private var session: ChatSession?
    @State private var request: PendingRequest?
    @State private var payment: PaymentCardState?
    @State private var answers: [String] = []
    @State private var paymentNotice: String?
    @State private var shopOffer: String?
    @State private var addingShop = false
    @State private var draft: Draft
    @State private var transcript: Transcript
    @State private var pages: HistoryPages?
    @State private var earlier = EarlierHistory.complete
    @State private var tray: AttachmentTray

    private static let requestAfterDraft = UserDefaults.standard.string(forKey: "requestAfterDraft")
    private static let finishTurnAfterDraft = UserDefaults.standard.string(forKey: "finishTurnAfterDraft")
    private static let replyAfterDraft = UserDefaults.standard.string(forKey: "replyAfterDraft")
    private static let pagesHistory = UserDefaults.standard.bool(forKey: "historyPages")

    private static let hermes = Bot(
        name: "default", displayName: "Hermes", description: nil, model: nil, isDefault: true, hasAvatar: false, canonicalSession: nil,
        meta: BotMeta(shape: "blob", color: "#8b5cf6", expression: "happy"), metaRevision: nil
    )

    private static let slashCommands = [
        SlashCommand(name: "/retry", summary: "Retry the last message (resend to agent)"),
        SlashCommand(name: "/refine", summary: "Review this conversation now and save lessons to memory/skills (usage: /refine [focus instructions])"),
        SlashCommand(name: "/review", summary: "Spawn an independent subagent to review the work just discussed (PR, code, docs) (usage: /review [review instructions])"),
        SlashCommand(name: "/resume", summary: "Resume a previously-named session (usage: /resume [name])"),
        SlashCommand(name: "/reasoning", summary: "Manage reasoning effort and display (usage: /reasoning [level|show|hide|full|clamp] [--global])"),
        SlashCommand(name: "/requesting-code-review", summary: "Pre-commit review: security scan, quality gates, auto-fix."),
        SlashCommand(name: "/status", summary: "Show session, model, token, and context info"),
    ]

    init(fixture: ChatFixture) {
        self.fixture = fixture
        _session = State(initialValue: fixture == .mentions ? ChatSession(fixture: Self.hermes, transcript: fixture.transcript, todos: []) : nil)
        _request = State(initialValue: Self.requestAfterDraft == nil ? fixture.request : nil)
        _payment = State(initialValue: fixture.paymentState)
        _paymentNotice = State(initialValue: fixture.paymentNotice)
        _shopOffer = State(initialValue: fixture.shopOffer)
        _draft = State(initialValue: Draft(fixture.presentation.draft))
        _transcript = State(initialValue: fixture.transcript)
        _tray = State(initialValue: AttachmentTray(items: fixture.presentation.attachments))
        _earlier = State(initialValue: [.earlierLoading: .loading, .earlierFailed: .failed][fixture] ?? .complete)
    }

    var body: some View {
        #if os(iOS)
        NavigationStack(path: .constant([0])) {
            Text("Crew")
                .navigationTitle("Crew")
                .navigationDestination(for: Int.self) { _ in chat }
        }
        #else
        NavigationStack { chat }
        #endif
    }

    private var chat: some View {
        ChatView(
            botName: "Hermes",
            profile: "default",
            avatar: BotAvatar(
                bot: Self.hermes,
                status: fixture == .conversation ? .waiting(.approval) : .idle,
                photo: nil,
                size: 28
            ),
            transcript: fixture.isLive ? transcript.visible : transcript,
            emptyState: EmptyView(),
            mentionable: bots.bots.filter { $0.id != "default" },
            slashCommands: fixture == .slash ? Self.slashCommands : [],
            draft: draft,
            tray: tray,
            request: request,
            payment: payment,
            paymentNotice: paymentNotice,
            shopOffer: shopOffer,
            offlineReason: fixture == .offline ? "Can't reach hermes.example.com" : nil,
            activity: fixture == .conversation ? "Preparing terminal" : nil,
            models: fixture == .limitFailure ? Snapshot.limitModels : nil,
            earlier: earlier,
            pinKey: [.a2uiPinned, .a2uiPinnedSheet, .a2uiUpdates, .a2uiSaved, .a2uiTimer].contains(fixture) ? "default" : nil,
            teammates: Self.teammates(for: fixture),
            teammatesAreStale: fixture == .teammateWaitsFailed,
            presentation: fixture.presentation,
            actions: ChatActions(
                send: { text, _, _, mode in send(text, mode: mode) },
                stop: stop,
                respond: { _, choice, _ in answer(choice) },
                unqueue: { id in returnToDraft(transcript.dropWaiting { $0.id == id }) },
                answer: { _, answers in answer(answers) },
                dismissPaymentNotice: { paymentNotice = nil },
                addShop: { _ in addingShop = true },
                dismissShopOffer: { shopOffer = nil },
                loadEarlier: loadEarlier,
                react: { id, side, emoji in transcript.setReactions(emoji.map { [Reaction(emoji: $0, author: "user")] } ?? [], on: side, row: nil, in: id) }
            )
        )
        .environment(\.chatSession, session)
        .environment(\.attachmentSource, session)
        .toolbar {
            if [.a2uiPinned, .a2uiPinnedSheet].contains(fixture) {
                ToolbarItem(placement: .primaryAction) {
                    Menu("Chat Options", systemImage: "ellipsis") {
                        Button("Compact Chat…", systemImage: "arrow.down.right.and.arrow.up.left") {}
                    }
                }
            }
        }
        .task {
            guard fixture == .composerLine, let rows = ChatFixture.recordedRows() else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard Self.pagesHistory else { return transcript = Transcript(history: rows).visible }
            var pages = HistoryPages()
            pages.merge(latest: Array(rows.suffix(BotStore.pageRows)))
            self.pages = pages
            transcript = pages.transcript
            earlier = pages.reachedStart ? .complete : .more
        }
        .onChange(of: draft.text) { old, new in
            if new == Self.requestAfterDraft { request = fixture.request }
            if new == Self.finishTurnAfterDraft { transcript.apply(.messageComplete(text: "Deployed to staging.", status: .complete, error: nil)) }
            if let trigger = Self.replyAfterDraft, new.components(separatedBy: trigger).count > old.components(separatedBy: trigger).count { replyFromAnotherClient() }
        }
        .sheet(isPresented: $addingShop) {
            AddShopSheet(profile: "default", site: shopOffer ?? "") { _ in }
        }
        .overlay(alignment: .topLeading) {
            if fixture.isPayment || [.question, .questions, .questionsSnacks, .questionLong, .questionExpired].contains(fixture) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("request-log")
                    .accessibilityLabel("Request log")
                    .accessibilityValue(answers.isEmpty ? "none" : answers.joined(separator: ","))
            }
            if Self.replyAfterDraft != nil {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("stream-state")
                    .accessibilityLabel("Stream state")
                    .accessibilityValue(transcript.turns.last?.status == .streaming ? "streaming" : "idle")
            }
            if Self.pagesHistory {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("history-state")
                    .accessibilityLabel("History state")
                    .accessibilityValue(String(describing: earlier))
            }
        }
    }

    private func send(_ text: String, mode: SendMode) {
        guard transcript.turns.last?.status == .streaming else {
            transcript.begin(prompt: text)
            Task {
                for delta in ["On", " it", "."] {
                    try? await Task.sleep(for: .milliseconds(150))
                    transcript.apply(.messageDelta(delta))
                }
                transcript.apply(.messageComplete(text: "On it.", status: .complete, error: nil))
            }
            return
        }
        transcript.wait(Prompt(text: text, sentAt: .now), as: mode == .queue ? .queued : .steer)
        Task {
            try? await Task.sleep(for: .seconds(10))
            guard mode == .queue else {
                transcript.apply(.toolComplete(id: "t5-w2", duration: 3, summary: nil, result: "{}"))
                transcript.apply(.messageDelta("Good call, switching to the staging context."))
                return transcript.apply(.toolStart(id: "t6", name: "terminal", context: "kubectl config use-context staging", arguments: "{}"))
            }
            transcript.apply(.messageComplete(text: "Applied to staging.", status: .complete, error: nil))
            if let next = transcript.dequeue() { transcript.begin(prompt: next.text) }
        }
    }

    private func loadEarlier() {
        guard earlier == .more, var pages, let rows = ChatFixture.recordedRows() else { return }
        earlier = .loading
        Task {
            try? await Task.sleep(for: .milliseconds(UserDefaults.standard.integer(forKey: "pageDelay")))
            pages.prepend(older: Array(rows.dropLast(pages.rows.count).suffix(BotStore.pageRows)))
            self.pages = pages
            transcript = pages.transcript
            earlier = pages.reachedStart ? .complete : .more
        }
    }

    private func replyFromAnotherClient() {
        transcript.begin(remote: "Sent from the Mac: what's on for tomorrow?", displayKind: nil, at: .now)
        Task {
            for line in 1...8 {
                try? await Task.sleep(for: .milliseconds(250))
                transcript.apply(.messageDelta("Line \(line) of the reply from the Mac streams in here. "))
            }
            transcript.apply(.messageComplete(text: "", status: .complete, error: nil))
        }
    }

    private func stop() {
        let dropped = transcript.dropWaiting()
        transcript.apply(.messageComplete(text: "", status: .interrupted, error: nil))
        returnToDraft(dropped)
    }

    private func returnToDraft(_ texts: [String]) {
        draft.text = ([draft.text] + texts).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private func answer(_ reply: [String: String]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        answers.append("clarify.respond \(String(decoding: (try? encoder.encode(reply)) ?? Data(), as: UTF8.self))")
        request = nil
    }

    private func answer(_ choice: ApprovalChoice) {
        guard fixture.isPayment else { return }
        answers.append("approval.respond \(choice.rawValue)")
        guard choice == .once else { return request = nil }
        payment?.isApproved = true
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            request = nil
        }
    }
}

extension ChatFixtureScreen {
    static func teammates(for fixture: ChatFixture) -> [TeammateDelivery] {
        let now = Date.now
        if fixture == .teammateWaitsFailed {
            return [
                TeammateDelivery(id: "d3", target: "quill", state: .waitingOnYou, since: now.addingTimeInterval(-90), preview: "Deploy to staging.", waitingOn: "approval"),
                TeammateDelivery(id: "d1", target: "scout", state: .failed, since: now.addingTimeInterval(-2 * 3600), preview: "Book the 07:10 flight.", reason: "runtime_offline"),
                TeammateDelivery(id: "d2", target: "relay-with-a-very-long-profile-name", state: .failed, since: now.addingTimeInterval(-9 * 60), preview: "Forward the invoice.", reason: "unknown_outcome"),
            ]
        }
        guard fixture == .teammateWaits else { return [] }
        return TeammateWaits.grouped([
            TeammateDelivery(id: "d2", target: "quill", state: .waitingOnYou, since: now.addingTimeInterval(-140), preview: "Draft the release notes.", waitingOn: "clarify"),
            TeammateDelivery(id: "d1", target: "scout", state: .working, since: now.addingTimeInterval(-5 * 60), preview: "Find three direct flights to Lisbon for the long weekend."),
            TeammateDelivery(id: "d3", target: "ada", state: .queued, since: now.addingTimeInterval(-20), preview: "Summarise the survey results."),
            TeammateDelivery(id: "d4", target: "forge", state: .claimed, since: now.addingTimeInterval(-3600), preview: "Tag the release."),
            TeammateDelivery(id: "d5", target: "ada", state: .queued, since: now.addingTimeInterval(-50), preview: "Plot the survey results."),
            TeammateDelivery(id: "d6", target: "ada", state: .queued, since: now.addingTimeInterval(-80), preview: "Email the survey results."),
            TeammateDelivery(id: "d7", target: "scout", state: .queued, since: now.addingTimeInterval(-200), preview: "Then book the hotel."),
        ])
    }
}

extension ChatFixture {
    static func recordedHistory() -> Transcript? {
        recordedRows().map { Transcript(history: $0).visible }
    }

    static func recordedRows() -> [HistoryRow]? {
        guard let path = UserDefaults.standard.string(forKey: "historyFile"),
              let data = FileManager.default.contents(atPath: path),
              let page = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let rows = page["messages"] as? [[String: Any]]
        else { return nil }
        let copies = max(UserDefaults.standard.integer(forKey: "historyCopies"), 1)
        let repeated = (0..<copies).flatMap { copy in
            rows.map { row in
                var row = row
                row["id"] = copy * 10_000 + (row["id"] as? Int ?? 0)
                row["timestamp"] = (row["timestamp"] as? Double ?? 0) - Double(copies - 1 - copy) * 86_400
                if let call = row["tool_call_id"] as? String { row["tool_call_id"] = "c\(copy)-\(call)" }
                if let calls = row["tool_calls"] as? [[String: Any]] {
                    row["tool_calls"] = calls.map { call in call.merging(["id": "c\(copy)-\(call["id"] as? String ?? "")"]) { $1 } }
                }
                return row
            }
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let encoded = try? JSONSerialization.data(withJSONObject: repeated) else { return nil }
        return try? decoder.decode([HistoryRow].self, from: encoded)
    }
}
