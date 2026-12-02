import Foundation
import Testing

private func block(root: String, extra: String = "") -> String {
    """
    [{"version": "v0.9", "createSurface": {"surfaceId": "s", "catalogId": "https://crew.gustaf.dev/catalogs/crew/v1.json"}},
     {"version": "v0.9", "updateComponents": {"surfaceId": "s", "components": [\(root)\(extra)]}}]
    """
}

private let chart = #"{"id": "chart", "component": "Chart", "kind": "bar", "labels": ["a"], "values": [1]}"#
private let label = #"{"id": "label", "component": "Text", "text": "Go"}"#

@MainActor @Test func aColumnOfVisualsIsInlineAndAnythingInteractiveOrCardRootedIsACard() throws {
    let column = { (children: String, extra: String) in try surface(block(root: #"{"id": "root", "component": "Column", "children": [\#(children)]}"#, extra: ", " + extra)).isInline }

    #expect(try column(#""chart""#, chart))
    #expect(try column(#""chart""#, #"{"id": "chart", "component": "Table", "columns": ["a"], "rows": [["1"]]}"#))
    #expect(try !column(#""chart", "go""#, chart + ", " + label + #", {"id": "go", "component": "Button", "child": "label", "action": {"event": {"name": "go"}}}"#))
    #expect(try !column(#""steps""#, #"{"id": "steps", "component": "Steps", "items": [{"text": "Boil", "seconds": 60}]}"#))
    #expect(try column(#""steps""#, #"{"id": "steps", "component": "Steps", "items": ["Boil"]}"#))
    #expect(try !surface(block(root: #"{"id": "root", "component": "Card", "child": "chart"}"#, extra: ", " + chart)).isInline)
}

@MainActor @Test func anInlineVisualNeverBecomesThePinnableCard() throws {
    let card = block(root: #"{"id": "root", "component": "Card", "child": "label"}"#, extra: ", " + label).replacing(#""s""#, with: #""the-card""#)
    let visual = block(root: #"{"id": "root", "component": "Column", "children": ["chart"]}"#, extra: ", " + chart).replacing(#""s""#, with: #""the-chart""#)
    let turn = { (id: String, source: String, minutes: Double) in
        let start = Date.now.addingTimeInterval(-minutes * 60)
        return Turn(id: id, prompt: nil, hiddenText: nil, reply: "Here.\n\n```a2ui\n\(source)\n```", status: .complete, startedAt: start, finishedAt: start.addingTimeInterval(5))
    }
    let store = SurfaceStore()
    store.sync(Transcript(turns: [turn("1", card, 2), turn("2", visual, 1)]))

    #expect(store.newest?.surface == "the-card")
    #expect(store.cardTurns["the-chart"] != nil)
}
