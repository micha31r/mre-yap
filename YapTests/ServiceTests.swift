import Foundation
import Testing
@testable import Yap


struct ServiceTests {
    @Test func transcribingSendsTheAudioAndEachTerm() async throws {
        let server = FakeServer { request in
            request.path == "/v1/transcribe" ? .init(body: #"{"transcript": "hi"}"#) : .init(body: #"{"email": "a@b.c"}"#)
        }
        let session = try await server.makeSession()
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

    // The service refuses a context field that it does not know, or that is null.
    @Test func correctingUsesTheServicesFieldNames() async throws {
        let server = FakeServer { request in
            request.path == "/v1/correct" ? .init(body: #"{"text": "Hi."}"#) : .init(body: #"{"email": "a@b.c"}"#)
        }
        let session = try await server.makeSession()
        let surroundings = FocusedElement.Surroundings(textBefore: "Dear", selectedText: "x", textAfter: "bye")
        let context = CorrectionContext(appName: "Mail", surroundings: surroundings, vocabulary: ["Anaïs"])
        _ = try await session.request { try await $0.correct(["hi"], context: context) }
        _ = try await session.request { try await $0.correct(["hi"], context: CorrectionContext(vocabulary: [])) }

        let bodies = server.requests.suffix(2).map { request in
            try? JSONSerialization.jsonObject(with: Data(request.body.utf8)) as? NSDictionary
        }
        let fullContext: NSDictionary = [
            "app": "Mail",
            "text_before_cursor": "Dear",
            "selected_text": "x",
            "text_after_cursor": "bye",
            "vocabulary": ["Anaïs"],
        ]
        #expect(bodies.first == ["transcripts": ["hi"], "context": fullContext] as NSDictionary)
        #expect(bodies.last == ["transcripts": ["hi"], "context": ["vocabulary": []]] as NSDictionary)
    }

    // The example from RFC 7636, which the server's tests use too.
    @Test func theBrowserGetsTheChallengeOfTheVerifier() throws {
        let login = BrowserLogin(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", state: "a&b")
        let url = login.makeURL(for: Preferences.defaultServer)

        #expect(url.absoluteString == "https://mre-transcription.vercel.app/v1/app_login"
            + "?code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&state=a%26b")
    }

    @Test func theBrowsersCodeLogsIn() async throws {
        let server = FakeServer { request in
            request.path == "/v1/app_login/finish"
                ? .init(body: #"{"session_token": "new token"}"#)
                : .init(body: #"{"email": "a@b.c"}"#)
        }
        let session = try await server.makeSession()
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
    }

    @Test func anEndedSessionLogsOut() async throws {
        let server = FakeServer { request in
            request.path == "/v1/usage" ? .init(status: 401) : .init(body: #"{"email": "a@b.c"}"#)
        }
        let session = try await server.makeSession()
        #expect(session.account?.email == "a@b.c")

        await #expect(throws: ServiceError.loggedOut) {
            try await session.request { try await $0.loadUsage() }
        }
        #expect(!session.isLoggedIn)
    }

    @Test func errorsShowWhatTheServiceSays() async throws {
        let server = FakeServer { request in
            switch request.path {
            case "/v1/usage":
                .init(status: 422, body: #"{"detail": [{"msg": "Too long."}, {"msg": "Too odd."}]}"#)
            case "/v1/instructions":
                .init(status: 429, body: #"{"detail": "The limit is reached."}"#)
            default:
                .init(body: #"{"email": "a@b.c"}"#)
            }
        }
        let session = try await server.makeSession()

        await #expect(throws: ServiceError.refused("Too long. Too odd.")) {
            try await session.request { try await $0.loadUsage() }
        }
        await #expect(throws: ServiceError.refused("The limit is reached.")) {
            try await session.request { try await $0.loadInstructions() }
        }
    }

    @Test func instructionsLoadWithAndWithoutTheDefault() throws {
        let decoder = JSONDecoder.snakeCase
        let own = try decoder.decode(Instructions.self, from: Data(#"{"instructions": "a"}"#.utf8))
        let both = try decoder.decode(
            Instructions.self,
            from: Data(#"{"instructions": "a", "default_instructions": "b"}"#.utf8)
        )

        #expect(own.defaultInstructions == nil)
        #expect(both.defaultInstructions == "b")
    }
}
