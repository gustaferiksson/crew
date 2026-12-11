import Foundation

enum HostedLoad: Equatable {
    case loading
    case ready
    case failed
    case unavailable(HostedUnavailable)
}

enum HostedUnavailable: Equatable {
    case server
    case offInBot
    case signedOut
}

enum HostedAttempt: Equatable {
    case starting
    case waiting
    case failed(String)
}

@Observable
final class HostedStore {
    private(set) var apps: [HostedApp] = []
    private(set) var order: [String] = []
    private(set) var rows: [String: HostedRow] = [:]
    private(set) var load = HostedLoad.loading
    private(set) var attempts: [String: HostedAttempt] = [:]
    private let isFixture: Bool

    init() {
        isFixture = false
    }

    init(fixture apps: [HostedApp], rows: [HostedRow], load: HostedLoad = .ready, attempts: [String: HostedAttempt] = [:]) {
        self.apps = apps
        self.order = rows.map(\.connector)
        self.rows = Dictionary(uniqueKeysWithValues: rows.map { ($0.connector, $0) })
        self.load = load
        self.attempts = attempts
        isFixture = true
    }

    var connected: Set<String> {
        Set(rows.values.filter { $0.state == .connected }.map(\.connector))
    }

    func state(of app: HostedApp) -> HostedState {
        rows[app.slug]?.state ?? .available
    }

    func reload(gateway: Gateway, profile: String, server: URL, urlSession: URLSession) async {
        guard !isFixture else { return }
        do {
            let listParams: [String: JSONValue] = ["profile": .string(profile), "owner": Self.account]
            let list = try await gateway.call("connectors.list", listParams, as: HostedList.self)
            guard list.available else { return await closed(profile: profile, server: server, urlSession: urlSession) }
            let catalogParams: [String: JSONValue] = ["profile": .string(profile)]
            let catalog = try await gateway.call("connectors.catalog", catalogParams, as: HostedCatalog.self)
            apps = catalog.connectors
            order = list.connectors.map(\.connector)
            rows = Dictionary(list.connectors.map { ($0.connector, $0) }, uniquingKeysWith: { first, _ in first })
            load = .ready
        } catch GatewayError.rpc(4031, _) {
            await closed(profile: profile, server: server, urlSession: urlSession)
        } catch GatewayError.rpc(4032, _) {
            load = .unavailable(.signedOut)
        } catch {
            if apps.isEmpty { load = .failed }
        }
    }

    func connect(_ app: HostedApp, gateway: Gateway, profile: String, server: URL, urlSession: URLSession, browse: @escaping @Sendable (URL) async throws -> Void) async {
        guard !isFixture, attempts[app.slug] != .starting, attempts[app.slug] != .waiting else { return }
        attempts[app.slug] = .starting
        let reconnect: Bool
        if case .needsSignIn = state(of: app) { reconnect = true } else { reconnect = false }
        let params: [String: JSONValue] = ["profile": .string(profile), "owner": Self.account, "connectors": .array([.string(app.slug)]), "reconnect": .bool(reconnect)]
        let operation: HostedOperation
        do {
            operation = try await gateway.call("connectors.connect", params, as: HostedOperation.self, timeout: .seconds(60))
        } catch GatewayError.rpc(_, let message) {
            return attempts[app.slug] = .failed(message)
        } catch {
            return attempts[app.slug] = .failed(error.localizedDescription)
        }
        guard let target = operation.targets.first(where: { $0.name == app.slug }) else {
            return attempts[app.slug] = .failed(String(localized: "Hermes didn't start the connection."))
        }
        if target.state == "connected" {
            attempts[app.slug] = nil
            return await reload(gateway: gateway, profile: profile, server: server, urlSession: urlSession)
        }
        guard let url = target.connectUrl.flatMap(URL.init(string:)), url.scheme == "https" else {
            return attempts[app.slug] = .failed(target.detail ?? String(localized: "Hermes didn't return a sign-in link."))
        }
        attempts[app.slug] = .waiting
        let browser = Task { try? await browse(url) }
        defer { browser.cancel() }
        await poll(app, operation: operation.opId, gateway: gateway, profile: profile, server: server, urlSession: urlSession)
    }

    func cancel(_ app: HostedApp) {
        attempts[app.slug] = nil
    }

    private func poll(_ app: HostedApp, operation: String, gateway: Gateway, profile: String, server: URL, urlSession: URLSession) async {
        let params: [String: JSONValue] = ["profile": .string(profile), "owner": Self.account, "op_id": .string(operation)]
        for _ in 0..<300 {
            guard (try? await Task.sleep(for: .seconds(2))) != nil, attempts[app.slug] == .waiting else { return }
            let status: HostedOperation
            do {
                status = try await gateway.call("connectors.operation.status", params, as: HostedOperation.self)
            } catch GatewayError.rpc(4004, _) {
                attempts[app.slug] = nil
                return await reload(gateway: gateway, profile: profile, server: server, urlSession: urlSession)
            } catch {
                continue
            }
            guard let target = status.targets.first(where: { $0.name == app.slug }) else { continue }
            if target.state == "connected" {
                attempts[app.slug] = nil
                return await reload(gateway: gateway, profile: profile, server: server, urlSession: urlSession)
            }
            if ["failed", "expired", "not_connected", "skipped"].contains(target.state) {
                return attempts[app.slug] = .failed(target.detail ?? String(localized: "The sign-in didn't finish. Try again."))
            }
        }
        attempts[app.slug] = .failed(String(localized: "The sign-in expired. Try again."))
    }

    private func closed(profile: String, server: URL, urlSession: URLSession) async {
        var request = hermesRequest("api/config", on: server)
        request.url?.append(queryItems: [URLQueryItem(name: "profile", value: profile), URLQueryItem(name: "include_defaults", value: "false")])
        let config = try? await fetch(request, with: urlSession, as: JSONValue.self)
        load = .unavailable(config.map(connectorsDisabled) == true ? .offInBot : .server)
    }

    private static let account = JSONValue.object(["type": .string("account")])
}
