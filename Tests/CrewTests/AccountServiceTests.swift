import Foundation
import Testing

private let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/mcp")

@Test func gmailEntryMatchesTheRecordedRawConfig() throws {
    let recorded = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: fixtures.appending(path: "servers-add-google.crew-test.json")))
    guard case .object(let root) = recorded, case .object(let raw) = root["raw"] ?? .null, let stored = raw["gmail"] else { throw CocoaError(.fileReadCorruptFile) }
    let gmail = try #require(accountServices.first { $0.name == "gmail" })
    #expect(.object(gmail.config(including: Set(gmail.reads))) == stored)
}

@Test func everyGoogleEntryIsUntrustedStatelessAndListsOnlyTheSwitchedOnTools() throws {
    for service in accountServices {
        let config = service.config(including: [service.reads[0], service.writes[0], "not_a_tool"])
        #expect(config["trust"] == .string("untrusted"))
        #expect(config["protocol"] == .string("stateless"))
        #expect(config["tools"] == .object(["include": .array([.string(service.reads[0]), .string(service.writes[0])])]))
        #expect(service.host.hasSuffix(".googleapis.com"))
        #expect(connectionLooks[service.name]?.title == service.title)
        #expect(Set(service.reads).isDisjoint(with: service.writes))
    }
    #expect(Set(accountServices.map(\.name)).count == accountServices.count)
}
