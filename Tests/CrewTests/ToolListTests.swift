import Foundation
import Testing

private let recorded = (try? String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/mcp/config-toollist.v0.23.6.json"), encoding: .utf8)) ?? ""

private func sentList(_ body: Data?) throws -> [String]? {
    guard let body, case .object(let root) = try JSONDecoder().decode(JSONValue.self, from: body),
          case .object(let config) = root["config"] ?? .null,
          case .object(let toolsets) = config["platform_toolsets"] ?? .null,
          case .array(let list) = toolsets["cli"] ?? .null
    else { return nil }
    return list.compactMap { if case .string(let name) = $0 { name } else { nil } }
}

@Test func aBotWithAnUnlistedServerGetsItAppendedToItsToolList() throws {
    let without = recorded.replacing(#","delegation","deepwiki""#, with: #","delegation""#)
    #expect(without != recorded)

    let list = try #require(try sentList(try toolListWrite(for: without)))
    #expect(list.last == "deepwiki")
    #expect(list.dropLast().contains("delegation"))
    #expect(list.count == 13)
}

@Test func aListThatAlreadyNamesTheEnabledServersIsNotRewritten() throws {
    #expect(try toolListWrite(for: recorded) == nil)
}

@Test func aDisabledServerLeavesTheToolListAndRestKeepsItsOrder() throws {
    let disabled = recorded.replacing(#""enabled":true"#, with: #""enabled":false"#)
    let list = try #require(try sentList(try toolListWrite(for: disabled)))
    #expect(!list.contains("deepwiki"))
    #expect(list.count == 12)
    #expect(list.first == "browser")
}

@Test func aRemovedServerIsDroppedByName() throws {
    let deleted = recorded.replacing(#""mcp_servers":{"deepwiki":{"url":"https://mcp.deepwiki.com/mcp","enabled":true}}"#, with: #""mcp_servers":{}"#)
    let list = try #require(try sentList(try toolListWrite(for: deleted, removing: "deepwiki")))
    #expect(!list.contains("deepwiki"))
    #expect(list.count == 12)
}

@Test func aBotWithoutAnExplicitToolListIsLeftAlone() throws {
    #expect(try toolListWrite(for: #"{"mcp_servers":{"deepwiki":{"url":"https://mcp.deepwiki.com/mcp"}}}"#) == nil)
    #expect(try toolListWrite(for: #"{"platform_toolsets":{"cli":"hermes-cli"},"mcp_servers":{"deepwiki":{"url":"u"}}}"#) == nil)
}
