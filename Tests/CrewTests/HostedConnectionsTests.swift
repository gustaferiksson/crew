import Foundation
import Testing

nonisolated private let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "fixtures/connectors")

nonisolated private func recorded<Value: Decodable>(_ name: String, as type: Value.Type) throws -> Value {
    try JSONDecoder().decode(type, from: Data(contentsOf: fixtures.appending(path: "\(name).v1.0.0.json")))
}

private func row(_ slug: String, status: String?) -> HostedRow {
    HostedRow(connector: slug, connected: false, connectionStatus: status, statusReason: nil)
}

struct HostedConnectionsTests {
    @Test func theRecordedCatalogAndListDecode() throws {
        let catalog = try recorded("connectors.catalog", as: HostedCatalog.self).connectors
        let list = try recorded("connectors.list", as: HostedList.self)
        #expect(catalog.count == 60)
        #expect(Set(catalog.map(\.category)).count == 8)
        #expect(catalog.allSatisfy { $0.logoURL?.absoluteString == "https://logos.composio.dev/api/\($0.slug)" })
        #expect(list.available)
        #expect(list.connectors.count == 60)
        #expect(list.connectors.allSatisfy { $0.state == .available })
        #expect(list.connectors.map(\.connector).prefix(4) == ["gmail", "googlecalendar", "notion", "slack"])
    }

    @Test func popularIsTheFirstEightOfTheListThenCategoriesAlphabetically() throws {
        let catalog = try recorded("connectors.catalog", as: HostedCatalog.self).connectors
        let order = try recorded("connectors.list", as: HostedList.self).connectors.map(\.connector)
        let sections = hostedSections(apps: catalog, order: order, connected: [], query: "")
        #expect(sections.first?.title == "Popular")
        #expect(sections.first?.apps.map(\.slug) == ["gmail", "googlecalendar", "notion", "slack", "supabase", "googledrive", "googledocs", "linear"])
        let titles = sections.dropFirst().map(\.title)
        #expect(titles == titles.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
        #expect(Set(titles).count == 8)
        let shown = sections.flatMap(\.apps).map(\.slug)
        #expect(shown.count == 60 && Set(shown).count == 60)
    }

    @Test func aConnectedAppLeavesPopularButStaysListed() throws {
        let catalog = try recorded("connectors.catalog", as: HostedCatalog.self).connectors
        let order = try recorded("connectors.list", as: HostedList.self).connectors.map(\.connector)
        let sections = hostedSections(apps: catalog, order: order, connected: ["gmail"], query: "")
        #expect(sections.first?.apps.map(\.slug).first == "googlecalendar")
        #expect(sections.flatMap(\.apps).contains { $0.slug == "gmail" })
    }

    @Test func searchMatchesNameSlugDescriptionAndCategoryWithoutPopular() throws {
        let catalog = try recorded("connectors.catalog", as: HostedCatalog.self).connectors
        let order = try recorded("connectors.list", as: HostedList.self).connectors.map(\.connector)
        let names = { (query: String) in hostedSections(apps: catalog, order: order, connected: [], query: query).flatMap(\.apps).map(\.name) }
        #expect(names("google calendar") == ["Google Calendar"])
        #expect(names("adobe_marketing") == ["Adobe Marketing Agent"])
        #expect(names("commerce").count == 2)
        #expect(hostedSections(apps: catalog, order: order, connected: [], query: "slack").map(\.title) == ["Communication"])
        #expect(names("no such app").isEmpty)
    }

    @Test func listStatusesMapToWhatTheSheetShows() {
        #expect(row("a", status: nil).state == .available)
        #expect(row("a", status: "active").state == .connected)
        #expect(row("a", status: "pending").state == .pending)
        #expect(["failed", "expired", "revoked", "inactive"].allSatisfy { row("a", status: $0).state == .needsSignIn(nil) })
    }

    @Test func aClosedGateIsTheServersOrTheBotsConfig() throws {
        let off = try recorded("connectors.list.config-off", as: HostedList.self)
        #expect(!off.available && off.connectors.isEmpty)
        #expect(connectorsDisabled(in: try JSONDecoder().decode(JSONValue.self, from: Data(#"{"tools": {"connectors": {"enabled": false}}}"#.utf8))))
        #expect(connectorsDisabled(in: try JSONDecoder().decode(JSONValue.self, from: Data(#"{"tools": {"connectors": false}}"#.utf8))))
        #expect(!connectorsDisabled(in: try JSONDecoder().decode(JSONValue.self, from: Data(#"{"tools": {"connectors": {"enabled": true}}}"#.utf8))))
        #expect(!connectorsDisabled(in: try JSONDecoder().decode(JSONValue.self, from: Data("{}".utf8))))
    }

    @Test func theConnectionsToolsetIsTheBotsSwitch() throws {
        let toggle = try recorded("tools.toolsets.connections.toggle", as: JSONValue.self)
        guard case .object(let fields) = toggle, case .object(let before) = fields["before"] ?? .null, case .object(let after) = fields["after"] ?? .null else { Issue.record("shape"); return }
        #expect(before["enabled"] == .bool(true) && after["enabled"] == .bool(false))
        let list = try recorded("connectors.list.toolset-off", as: HostedList.self)
        #expect(list.available && list.connectors.count == 60)
    }
}
