import Foundation
import Testing

private let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/mcp")

private func reply(_ json: String) throws -> MCPReload {
    try JSONDecoder().decode(MCPReload.self, from: Data(json.utf8))
}

@Test func recordedReloadRepliesReadAsTheApplyOutcome() throws {
    let recorded = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: fixtures.appending(path: "reload.crew-test.json"))) as? [String: Any])
    let reloaded = try JSONDecoder().decode(MCPReload.self, from: JSONSerialization.data(withJSONObject: try #require(recorded["reloaded"])))
    #expect(reloaded.summary(for: "Vera") == "Vera has the new tools.")
    let confirm = try JSONDecoder().decode(MCPReload.self, from: JSONSerialization.data(withJSONObject: try #require(recorded["confirm_required"])))
    #expect(confirm.summary(for: "Vera").contains("/reload mcp now"))
}

@Test func reloadSessionOutcomesReadInPlainWords() throws {
    #expect(try reply(#"{"status":"reloaded","session":"applied"}"#).summary(for: "Vera") == "Vera has the new tools.")
    #expect(try reply(#"{"status":"reloaded","session":"unchanged"}"#).summary(for: "Vera") == "Nothing to change.")
    #expect(try reply(#"{"status":"reloaded","session":"busy"}"#).summary(for: "Vera") == "Applies when Vera finishes.")
    #expect(try reply(#"{"status":"reloaded","session":"applied","unavailable":["gmail","calendar"]}"#).summary(for: "Vera") == "Vera has the new tools. Not connected: gmail and calendar.")
}
