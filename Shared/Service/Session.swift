import Foundation
import Observation


/// The logged-in account on the current server.
@Observable
final class Session {
    private(set) var server: URL
    private(set) var token: String?

    private let tokenStore: TokenStore
    private let urlSession: URLSession

    var isLoggedIn: Bool {
        token != nil
    }

    init(server: URL, tokenStore: TokenStore, urlSession: URLSession = TranscriptionService.makeURLSession()) {
        self.server = server
        self.tokenStore = tokenStore
        self.urlSession = urlSession
        token = tokenStore.load(for: server)
    }

    func changeServer(to newServer: URL) {
        server = newServer
        token = tokenStore.load(for: newServer)
    }

    /// Calls `prepare` before anything can use the new session.
    func logIn(with login: BrowserLogin, callback: URL, prepare: (Account) -> Void) async throws {
        guard let code = login.readCode(from: callback) else {
            throw ServiceError.refused("The browser did not finish the login. Log in again.")
        }

        let loginService = TranscriptionService(server: server, token: nil, urlSession: urlSession)
        let newToken = try await loginService.finishLogin(code: code, verifier: login.verifier)
        let service = TranscriptionService(server: server, token: newToken, urlSession: urlSession)
        prepare(try await service.loadAccount())
        logIn(token: newToken)
    }

    func logIn(token newToken: String) {
        token = newToken
        tokenStore.save(newToken, for: server)
    }

    /// Logs out here even when the server cannot be reached.
    func logOut() async {
        let service = TranscriptionService(server: server, token: token, urlSession: urlSession)
        forgetToken()
        try? await service.logOut()
    }

    /// Runs requests as the logged-in account, and logs out when its session has ended.
    func request<Reply>(
        _ send: (TranscriptionService) async throws -> Reply
    ) async throws -> Reply {
        guard let token else {
            throw ServiceError.loggedOut
        }

        let service = TranscriptionService(server: server, token: token, urlSession: urlSession)

        do {
            return try await send(service)
        } catch ServiceError.loggedOut {
            // The person may have logged in again while this request was on its way.
            if self.token == token {
                forgetToken()
            }

            throw ServiceError.loggedOut
        }
    }

    private func forgetToken() {
        tokenStore.delete(for: server)
        token = nil
    }
}
