import Foundation
import Testing

@Test func sessionMutationCarriesTheFencesTheServerReported() throws {
    let mutation = SessionMutation(sessionID: RuntimeSessionID(rawValue: "a1b2c3"), profile: "crew-test", fences: SessionFences(revision: 4, executionGeneration: 9), operation: "rename", payload: ["title": .string("Bot Chat")])
    let sent = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(mutation)) as? [String: Any])

    #expect(Set(sent.keys) == ["session_id", "profile", "request_id", "expected_revision", "expected_generation", "operation", "payload"])
    #expect(sent["session_id"] as? String == "a1b2c3")
    #expect(sent["profile"] as? String == "crew-test")
    #expect(sent["expected_revision"] as? Int == 4)
    #expect(sent["expected_generation"] as? Int == 9)
    #expect(sent["operation"] as? String == "rename")
    #expect(sent["payload"] as? [String: String] == ["title": "Bot Chat"])
}

@Test func sessionFencesDecodeFromASnapshot() throws {
    let fences = try JSONDecoder().decode(SessionFences.self, from: Data(#"{"session_id":"a1b2c3","revision":7,"execution_generation":9,"running":false}"#.utf8))

    #expect(fences.revision == 7)
    #expect(fences.executionGeneration == 9)
}
