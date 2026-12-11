import Foundation
import Testing

private let resumeFixture = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/session.resume.v1.0.0.json")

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

@Test func hermes1ResumeAnswerCarriesTheFencesAndDecodesAsASnapshot() throws {
    let answer = try Data(contentsOf: resumeFixture)
    let fences = try JSONDecoder().decode(SessionFences.self, from: answer)
    let snapshot = try JSONDecoder().decode(LiveSnapshot.self, from: answer)

    #expect(fences.revision == 11)
    #expect(fences.executionGeneration == 10)
    #expect(snapshot.sessionID.rawValue == "local-ad7597d0")
    #expect(snapshot.running == false)
    #expect(snapshot.turnStartedAt == nil)
    #expect(snapshot.inflight == nil)
}

@Test func reattachAsksForMetadataOnly() throws {
    let sent = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(ReattachParams(sessionID: RuntimeSessionID(rawValue: "a1b2c3"), profile: "crew-test"))) as? [String: Any])

    #expect(sent["session_id"] as? String == "a1b2c3")
    #expect(sent["profile"] as? String == "crew-test")
    #expect(sent["omit_messages"] as? Bool == true)
}
