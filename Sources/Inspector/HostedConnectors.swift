import Foundation

nonisolated struct HostedApp: Decodable, Identifiable, Equatable, Sendable {
    let slug: String
    let name: String
    let description: String
    let category: String
    let logoURL: URL?

    var id: String { slug }

    private enum CodingKeys: String, CodingKey {
        case slug, name, description, category
        case logoURL = "logo_url"
    }
}

nonisolated struct HostedCatalog: Decodable, Sendable {
    let connectors: [HostedApp]
}

nonisolated enum HostedState: Equatable, Sendable {
    case available
    case pending
    case connected
    case needsSignIn(String?)
}

nonisolated struct HostedRow: Decodable, Equatable, Sendable {
    let connector: String
    let connected: Bool
    let connectionStatus: String?
    let statusReason: String?

    private enum CodingKeys: String, CodingKey {
        case connector, connected
        case connectionStatus = "connection_status"
        case statusReason = "status_reason"
    }

    var state: HostedState {
        if connected || connectionStatus == "active" { return .connected }
        guard let connectionStatus else { return .available }
        return connectionStatus == "pending" ? .pending : .needsSignIn(statusReason)
    }
}

nonisolated struct HostedList: Decodable, Sendable {
    let available: Bool
    let connectors: [HostedRow]
}

nonisolated struct HostedOperation: Decodable, Sendable {
    let opId: String
    let settled: Bool
    let targets: [Target]

    struct Target: Decodable, Sendable {
        let name: String
        let state: String
        let connectUrl: String?
        let detail: String?

        private enum CodingKeys: String, CodingKey {
            case name, state, detail
            case connectUrl = "connect_url"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case opId = "op_id"
        case settled, targets
    }
}

nonisolated struct HostedSection: Equatable, Identifiable, Sendable {
    let title: String
    let apps: [HostedApp]

    var id: String { title }
}

nonisolated func hostedSections(apps: [HostedApp], order: [String], connected: Set<String>, query: String) -> [HostedSection] {
    let matches = apps.filter { app in
        query.isEmpty || [app.name, app.slug, app.description, app.category].contains { $0.localizedStandardContains(query) }
    }
    let byName = { (lhs: HostedApp, rhs: HostedApp) in lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending }
    let popular = query.isEmpty ? Array(order.compactMap { slug in matches.first { $0.slug == slug && !connected.contains(slug) } }.prefix(8)) : []
    let rest = matches.filter { app in !popular.contains { $0.slug == app.slug } }
    let categories = Dictionary(grouping: rest, by: \.category)
    let sections = categories.map { HostedSection(title: $0.key, apps: $0.value.sorted(by: byName)) }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }

    return (popular.isEmpty ? [] : [HostedSection(title: String(localized: "Popular"), apps: popular)]) + sections
}

nonisolated func connectorsDisabled(in config: JSONValue) -> Bool {
    guard case .object(let root) = config, case .object(let tools) = root["tools"] ?? .null else { return false }
    if tools["connectors"] == .bool(false) { return true }
    guard case .object(let connectors) = tools["connectors"] ?? .null else { return false }
    return connectors["enabled"] == .bool(false)
}
