import Foundation
import Testing

@MainActor private func scratchFile() -> URL {
    URL.temporaryDirectory.appending(path: "crew-pins-\(UUID().uuidString)/pins.json")
}

private let recipe = ChatPins.Card(surface: "recipe", source: #"{"createSurface":{"surfaceId":"recipe"}}"#, finishedAt: .now + 60)
private let route = ChatPins.Card(surface: "route", source: #"{"createSurface":{"surfaceId":"route"}}"#, finishedAt: .now + 120)

@MainActor @Test func aNewCardPinsAndANewerOneReplacesIt() {
    let pins = ChatPins(fileURL: scratchFile())
    pins.arrived(recipe, in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["recipe"])
    pins.arrived(route, in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["route"])
    #expect(pins.cards(in: "scout").isEmpty)
}

@MainActor @Test func anUnpinnedCardStaysUnpinnedAfterARelaunch() {
    let file = scratchFile()
    let pins = ChatPins(fileURL: file)
    pins.arrived(recipe, in: "chef")
    pins.unpin("recipe", in: "chef")

    let relaunched = ChatPins(fileURL: file)
    relaunched.arrived(recipe, in: "chef")
    #expect(relaunched.cards(in: "chef").isEmpty)
    relaunched.arrived(ChatPins.Card(surface: recipe.surface, source: recipe.source, finishedAt: recipe.finishedAt + 5), in: "chef")
    #expect(relaunched.cards(in: "chef").isEmpty, "the same card reloaded from history with server time must not re-pin")
}

@MainActor @Test func anOlderCardArrivingAfterAnUnpinDoesNotPin() {
    let pins = ChatPins(fileURL: scratchFile())
    pins.arrived(route, in: "group:r1")
    pins.unpin("route", in: "group:r1")
    pins.arrived(recipe, in: "group:r1")
    #expect(pins.cards(in: "group:r1").isEmpty)
}

@MainActor @Test func aReusedSurfaceIdWithANewBlockPinsAgain() {
    let pins = ChatPins(fileURL: scratchFile())
    pins.arrived(recipe, in: "chef")
    pins.unpin("recipe", in: "chef")
    pins.arrived(ChatPins.Card(surface: "recipe", source: #"{"createSurface":{"surfaceId":"recipe","vegan":true}}"#, finishedAt: recipe.finishedAt + 30), in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["recipe"])
}

@MainActor @Test func cardsFromBeforeTheFileExistedNeverAutoPin() {
    let pins = ChatPins(fileURL: scratchFile())
    pins.arrived(ChatPins.Card(surface: "old", source: "{}", finishedAt: .now - 3600), in: "chef")
    #expect(pins.cards(in: "chef").isEmpty)
    #expect(pins.chats["chef"] == nil)
}

@MainActor @Test func cardsPinnedByHandStayWhenNewerCardsArrive() {
    let file = scratchFile()
    let pins = ChatPins(fileURL: file)
    pins.arrived(recipe, in: "chef")
    pins.pin("menu", blocks: ["menu block"], in: "chef")
    pins.pin("wine", blocks: ["wine block"], in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["wine", "menu", "recipe"], "newest pin first")

    pins.arrived(route, in: "chef")
    #expect(ChatPins(fileURL: file).cards(in: "chef").map(\.surface) == ["route", "wine", "menu"], "only the card that pinned itself is replaced")
    pins.unpin("wine", in: "chef")
    #expect(ChatPins(fileURL: file).cards(in: "chef").map(\.surface) == ["route", "menu"])
}

@MainActor @Test func keepingACardThatPinnedItselfMakesItStay() {
    let pins = ChatPins(fileURL: scratchFile())
    pins.arrived(recipe, in: "chef")
    pins.pin("recipe", blocks: [recipe.source], in: "chef")
    pins.arrived(route, in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["route", "recipe"])

    pins.arrived(ChatPins.Card(surface: "recipe", source: "{}", finishedAt: route.finishedAt + 30), in: "chef")
    #expect(pins.cards(in: "chef").map(\.surface) == ["route", "recipe"], "a new version of a kept card is already pinned")
    #expect(pins.cards(in: "chef").map(\.isKept) == [false, true])
}

@MainActor @Test func aFileFromBeforeSeveralPinsKeepsItsCards() throws {
    let file = scratchFile()
    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"since":0,"chats":{"chef":{"seen":{"fingerprint":"recipe:1","finishedAt":100},"pinned":"recipe"},"scout":{"seen":{"fingerprint":"route:1","finishedAt":200}}}}"#.utf8).write(to: file)

    let pins = ChatPins(fileURL: file)
    #expect(pins.cards(in: "chef").map(\.surface) == ["recipe"])
    #expect(pins.cards(in: "scout").isEmpty)
    #expect(pins.chats["scout"]?.seen?.fingerprint == "route:1")
}

@MainActor @Test func deletingABotClearsOnlyItsPinAndSignOutClearsAll() {
    let file = scratchFile()
    let pins = ChatPins(fileURL: file)
    pins.arrived(recipe, in: "chef")
    pins.arrived(route, in: "scout")
    pins.clear("chef")
    #expect(ChatPins(fileURL: file).chats.keys.sorted() == ["scout"])
    pins.reset()
    #expect(ChatPins(fileURL: file).chats.isEmpty)
    pins.arrived(ChatPins.Card(surface: "old", source: "{}", finishedAt: .now - 60), in: "scout")
    #expect(pins.cards(in: "scout").isEmpty, "Sign Out moves the watermark to now")
}
