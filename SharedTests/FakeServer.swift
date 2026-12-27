import Foundation
import os
@testable import Yap


/// Answers the requests of one test. Each test uses its own host.
nonisolated final class FakeServer: Sendable {
    struct Reply {
        var status = 200
        var body = "{}"
    }

    struct ReceivedRequest {
        let path: String
        let query: String?
        let authorization: String?
        let body: String
    }

    typealias Handler = @Sendable (ReceivedRequest) -> Reply

    let url = URL(string: "https://\(UUID().uuidString.lowercased()).test")!
    private let received = OSAllocatedUnfairLock(initialState: [ReceivedRequest]())
    private let handler: Handler

    var requests: [ReceivedRequest] {
        received.withLock { $0 }
    }

    init(handler: @escaping Handler) {
        self.handler = handler
        FakeServerProtocol.servers.withLock { $0[url.host()!] = self }
    }

    func countRequests(to path: String) -> Int {
        requests.count { $0.path == path }
    }

    /// Returns what the statistics got, such as "dictation.failed button no_speech".
    func readEvents() -> [String] {
        requests.filter { $0.path == "/v1/app_events" }.map { request in
            let event = try? JSONSerialization.jsonObject(with: Data(request.body.utf8)) as? [String: Any]
            return ["name", "source", "problem"].compactMap { event?[$0] as? String }.joined(separator: " ")
        }
    }

    func answer(_ request: ReceivedRequest) -> Reply {
        received.withLock { $0.append(request) }
        return handler(request)
    }

    @MainActor
    func makeSession() -> Session {
        let urlSession = TranscriptionService.makeURLSession(protocolClasses: [FakeServerProtocol.self])
        let tokenStore = TokenStore(service: "to.mre.yap.tests.\(UUID().uuidString)")
        let session = Session(server: url, tokenStore: tokenStore, urlSession: urlSession)
        session.logIn(token: "token")
        tokenStore.delete(for: url)
        return session
    }
}


nonisolated final class FakeServerProtocol: URLProtocol, @unchecked Sendable {
    static let servers = OSAllocatedUnfairLock(initialState: [String: FakeServer]())

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url, let server = Self.servers.withLock({ $0[url.host()!] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
            return
        }

        let received = FakeServer.ReceivedRequest(
            path: url.path(),
            query: url.query(),
            authorization: request.value(forHTTPHeaderField: "Authorization"),
            body: String(decoding: readBody(), as: UTF8.self)
        )
        let reply = server.answer(received)
        let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
    }

    private func readBody() -> Data {
        guard let stream = request.httpBodyStream else {
            return request.httpBody ?? Data()
        }

        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        stream.open()

        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)

            if count <= 0 {
                break
            }

            body.append(contentsOf: buffer[..<count])
        }

        stream.close()
        return body
    }
}
