import Foundation
import Network
import Observation

nonisolated func denyPayment(in sessionID: String, of profile: String, requestID: String, on server: String?) async -> Bool {
    guard let (stored, urlSession) = restoredURLSession(on: server), let gateway = await connectedGateway(to: stored.server, with: urlSession) else { return false }
    let answered = (try? await gateway.respondToApproval(requestID, with: "deny", in: RuntimeSessionID(rawValue: sessionID), profile: profile)) != nil
    await gateway.disconnect()
    return answered
}

@Observable
final class Connection {
    enum State {
        case signedOut, connecting, connected, unreachable
    }

    private(set) var state: State
    private(set) var session: StoredSession?
    private(set) var expired: StoredSession?
    private(set) var gateway: Gateway?
    private(set) var signInError: HermesError?
    private(set) var crewPush: PluginStatus?

    let urlSession: URLSession
    private let account: String
    private let cookieJar: HTTPCookieStorage
    private var statusTask: Task<Void, Never>?
    private var interfaces: [String]?

    init(account: String = "session") {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        let cookieJar = configuration.httpCookieStorage ?? HTTPCookieStorage.shared
        let stored = readKeychain(account: account).flatMap { try? JSONDecoder().decode(StoredSession.self, from: $0) }
        let session = stored?.cookies.isEmpty == true ? nil : stored
        restore(session?.cookies ?? [], into: cookieJar)
        self.urlSession = URLSession(configuration: configuration)
        self.account = account
        self.cookieJar = cookieJar
        self.session = session
        self.expired = session == nil ? stored : nil
        self.state = session == nil ? .signedOut : .connecting
        if let session { startGateway(for: session) }
    }

    init(fixture state: State, server: URL, name: String? = nil, installID: String = "fixture", signInError: HermesError? = nil, crewPush: PluginStatus? = nil, urlSession: URLSession = URLSession(configuration: .ephemeral)) {
        self.urlSession = urlSession
        self.account = "session"
        self.cookieJar = HTTPCookieStorage.shared
        self.session = state == .signedOut ? nil : StoredSession(server: server, installID: installID, cookies: [], name: name)
        self.state = state
        self.signInError = signInError
        self.crewPush = crewPush
    }

    var identity: StoredSession? {
        session ?? expired
    }

    var supportsPayments: Bool {
        crewPush?.supportsPayments == true
    }

    func monitorNetwork() async {
        for await path in NWPathMonitor() {
            let previous = interfaces
            interfaces = path.status == .satisfied ? path.availableInterfaces.map(\.name) : nil
            guard let gateway else { continue }
            guard path.status == .satisfied else {
                await gateway.disconnect()
                state = .unreachable
                continue
            }
            guard interfaces != previous else { continue }
            retry()
        }
    }

    func suspend() {
        guard let gateway else { return }
        Task { await gateway.disconnect() }
    }

    func retry() {
        guard let gateway else { return }
        if state != .connected { state = .connecting }
        Task { await gateway.reconnect() }
    }

    func start(_ session: StoredSession) throws {
        try saveKeychain(JSONEncoder().encode(session), account: account)
        cookieJar.removeCookies(since: .distantPast)
        restore(session.cookies, into: cookieJar)
        self.session = session
        expired = nil
        signInError = nil
        state = .connecting
        startGateway(for: session)
        retry()
    }

    func rename(_ name: String) {
        guard var renamed = session else { return }
        renamed.name = name.isEmpty ? nil : name
        guard renamed != session, let data = try? JSONEncoder().encode(renamed), (try? saveKeychain(data, account: account)) != nil else { return }
        session = renamed
    }

    func signOut() async {
        if let server = session?.server {
            var logout = hermesRequest("auth/logout", on: server, json: [:])
            logout.timeoutInterval = 5
            _ = try? await fetch(logout, with: urlSession, as: Empty.self)
        }
        endSession(nil)
    }

    func endFixtureSession() {
        session = nil
        state = .signedOut
    }

    private func startGateway(for session: StoredSession) {
        let gateway = Gateway(server: session.server, urlSession: urlSession) { [weak self] in
            guard let self else { throw CancellationError() }
            return try await self.mintTicket()
        }
        let statuses = gateway.statuses()
        statusTask = Task {
            for await status in statuses {
                if status == .connected {
                    state = .connected
                    Task { await refreshCrewPush() }
                }
                if status == .connecting, state != .unreachable { state = .connecting }
                if case .retrying = status { state = .unreachable }
                if case .stopped(let error) = status { endSession(error) }
            }
        }
        self.gateway = gateway
    }

    private func refreshCrewPush() async {
        guard let server = session?.server else { return }
        do {
            crewPush = try await paymentsCall("status", on: server, with: urlSession, as: PluginStatus.self)
        } catch HermesError.server(404, _) {
            crewPush = nil
        } catch {}
    }

    private func mintTicket() async throws -> String {
        guard let session else { throw HermesError.unauthorized }
        let ticket: WebSocketTicket = try await fetch(hermesRequest("api/auth/ws-ticket", on: session.server, json: [:]), with: urlSession)
        let status: ServerStatus = try await fetch(hermesRequest("api/status", on: session.server), with: urlSession)
        guard status.installId == session.installID else { throw HermesError.identityChanged }
        let cookies = (cookieJar.cookies ?? []).map {
            StoredCookie(name: $0.name, value: $0.value, domain: $0.domain, path: $0.path, expires: $0.expiresDate, isSecure: $0.isSecure)
        }
        if cookies != session.cookies, self.session == session {
            var updated = session
            updated.cookies = cookies
            try? saveKeychain(JSONEncoder().encode(updated), account: account)
            self.session = updated
        }
        return ticket.ticket
    }

    private func endSession(_ error: HermesError?) {
        statusTask?.cancel()
        if let gateway { Task { await gateway.disconnect() } }
        gateway = nil
        cookieJar.removeCookies(since: .distantPast)
        expired = error == nil ? nil : session
        expired?.cookies = []
        if let expired, let data = try? JSONEncoder().encode(expired) {
            try? saveKeychain(data, account: account)
        } else {
            deleteKeychain(account: account)
        }
        session = nil
        signInError = error
        state = .signedOut
    }
}
