import Foundation
import Testing
@testable import Yap


struct ServiceTests {
    @Test func transcribingSendsTheAudioAndEachTerm() async throws {
        let server = FakeServer { _ in
            .init(body: #"{"transcript": "hi"}"#)
        }
        let session = server.makeSession()
        let transcript = try await session.request { service in
            try await service.transcribe(Data("sound".utf8), vocabulary: ["Nguyen", "Kubernetes"])
        }

        #expect(transcript == "hi")
        let request = try #require(server.requests.last)
        #expect(request.authorization == "Bearer token")
        #expect(request.body.contains("name=\"audio\"; filename=\"piece.m4a\"\r\nContent-Type: audio/mp4\r\n\r\nsound\r\n"))
        #expect(request.body.contains("name=\"vocabulary\"\r\n\r\nNguyen\r\n"))
        #expect(request.body.contains("name=\"vocabulary\"\r\n\r\nKubernetes\r\n"))
    }

    // The service refuses a context field that it does not know.
    @Test func correctingUsesTheServicesFieldNames() async throws {
        let server = FakeServer { _ in
            .init(body: #"{"text": "Hi."}"#)
        }
        let session = server.makeSession()
        let context = CorrectionContext(
            app: "Mail",
            textBeforeCursor: "Dear",
            selectedText: "x",
            textAfterCursor: "bye",
            vocabulary: ["Anaïs"]
        )
        _ = try await session.request { try await $0.correct(["hi"], context: context) }

        let request = try #require(server.requests.last)
        let body = try JSONSerialization.jsonObject(with: Data(request.body.utf8)) as? NSDictionary
        let fullContext: NSDictionary = [
            "app": "Mail",
            "text_before_cursor": "Dear",
            "selected_text": "x",
            "text_after_cursor": "bye",
            "vocabulary": ["Anaïs"],
        ]
        #expect(body == ["transcripts": ["hi"], "context": fullContext] as NSDictionary)
    }

    // The example from RFC 7636, which the server's tests use too.
    @Test func theBrowserGetsTheChallengeOfTheVerifier() throws {
        let login = BrowserLogin(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", state: "a&b")
        let url = login.makeURL(for: Preferences.defaultServer)

        #expect(url.absoluteString == "https://mre-transcription.vercel.app/v1/app_login"
            + "?code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&state=a%26b")
    }

    @Test func theBrowsersCodeLogsIn() async throws {
        let server = FakeServer { _ in
            .init(body: #"{"session_token": "new token"}"#)
        }
        let session = server.makeSession()
        let login = BrowserLogin(verifier: "secret", state: "mine")

        await #expect(throws: ServiceError.self) {
            try await session.logIn(with: login, callback: URL(string: "mreyap://login?code=c&state=other")!)
        }
        #expect(session.token == "token")

        try await session.logIn(with: login, callback: URL(string: "mreyap://login?code=c&state=mine")!)
        #expect(session.token == "new token")

        let finish = try #require(server.requests.first { $0.path == "/v1/app_login/finish" })
        let body = try JSONSerialization.jsonObject(with: Data(finish.body.utf8)) as? NSDictionary
        #expect(body == ["code": "c", "code_verifier": "secret"])
        #expect(finish.authorization == nil)

        // Takes the token out of the Keychain again.
        await session.logOut()
    }

    @Test func anEndedSessionLogsOut() async throws {
        let server = FakeServer { _ in
            .init(status: 401)
        }
        let session = server.makeSession()

        await #expect(throws: ServiceError.loggedOut) {
            try await session.request { try await $0.loadUsage() }
        }
        #expect(!session.isLoggedIn)
    }

    @Test func errorsShowWhatTheServiceSays() async throws {
        let server = FakeServer { _ in
            .init(status: 429, body: #"{"detail": "The limit is reached."}"#)
        }
        let session = server.makeSession()

        await #expect(throws: ServiceError.refused("The limit is reached.")) {
            try await session.request { try await $0.loadUsage() }
        }
    }
}
