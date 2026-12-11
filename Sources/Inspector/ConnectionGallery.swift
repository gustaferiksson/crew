import Foundation

nonisolated enum ConnectionCategory: Sendable {
    case productivity
    case developer
}

nonisolated struct ConnectionLook: Equatable, Sendable {
    let title: String
    let category: ConnectionCategory
    let symbol: String
    var tokenPage: URL? = nil
}

nonisolated let connectionLooks: [String: ConnectionLook] = [
    "github": ConnectionLook(title: "GitHub", category: .developer, symbol: "chevron.left.forwardslash.chevron.right", tokenPage: URL(string: "https://github.com/settings/personal-access-tokens/new")),
    "granola": ConnectionLook(title: "Granola", category: .productivity, symbol: "note.text"),
    "zapier": ConnectionLook(title: "Zapier", category: .productivity, symbol: "bolt"),
]

nonisolated let connectionExtras = [
    MCPCatalogEntry(name: "github", description: "Repositories, issues, and pull requests on GitHub.", authType: "header", url: "https://api.githubcopilot.com/mcp/"),
    MCPCatalogEntry(name: "granola", description: "Meeting notes and transcripts from Granola.", authType: "oauth", url: "https://mcp.granola.ai/mcp"),
    MCPCatalogEntry(name: "zapier", description: "Actions in thousands of apps through your Zapier account.", authType: "oauth", url: "https://mcp.zapier.com/api/v1/connect"),
]
