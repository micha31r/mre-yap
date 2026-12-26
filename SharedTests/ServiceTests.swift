import Foundation
import os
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
            vocabulary: ["Anaïs"],
            knowledge: "Anaïs runs the shop."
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
            "knowledge": "Anaïs runs the shop.",
        ]
        #expect(body == ["transcripts": ["hi"], "context": fullContext] as NSDictionary)
    }

    @Test(arguments: [("jane.doe@example.com", "jan*****@example.com"), ("jo@example.com", "j*****@example.com")])
    func onlyTheStartOfAnEmailAddressShows(email: String, maskedEmail: String) {
        #expect(Account(id: "1", email: email).maskedEmail == maskedEmail)
    }

    // The example from RFC 7636, which the server's tests use too.
    @Test func theBrowserGetsTheChallengeOfTheVerifier() throws {
        let login = BrowserLogin(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", state: "a&b")
        let url = login.makeURL(for: Preferences.defaultServer)

        #expect(url.absoluteString == "https://api.yap.mre.to/v1/app_login"
            + "?code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&state=a%26b")
    }

    @Test func theBrowsersCodeLogsIn() async throws {
        let server = FakeServer { _ in
            .init(body: #"{"session_token": "new token", "id": "1", "email": "jane@example.com"}"#)
        }
        let session = server.makeSession()
        let login = BrowserLogin(verifier: "secret", state: "mine")

        await #expect(throws: ServiceError.self) {
            let callback = URL(string: "mreyap://login?code=c&state=other")!
            try await session.logIn(with: login, callback: callback) { _ in }
        }
        #expect(session.token == "token")

        var preparedAccounts: [String] = []
        try await session.logIn(with: login, callback: URL(string: "mreyap://login?code=c&state=mine")!) { account in
            #expect(session.token == "token")
            preparedAccounts.append(account.id)
        }
        #expect(preparedAccounts == ["1"])
        #expect(session.token == "new token")
        #expect(server.requests.last?.authorization == "Bearer new token")

        let finish = try #require(server.requests.first { $0.path == "/v1/app_login/finish" })
        let body = try JSONSerialization.jsonObject(with: Data(finish.body.utf8)) as? NSDictionary
        #expect(body == ["code": "c", "code_verifier": "secret"])
        #expect(finish.authorization == nil)

        // Takes the token out of the Keychain again.
        await session.logOut()
    }

    @Test func aLoginNeedsToKnowTheAccount() async throws {
        let server = FakeServer { request in
            request.path == "/v1/account" ? .init(status: 503) : .init(body: #"{"session_token": "new token"}"#)
        }
        let session = server.makeSession()
        let login = BrowserLogin(verifier: "secret", state: "mine")

        await #expect(throws: ServiceError.self) {
            let callback = URL(string: "mreyap://login?code=c&state=mine")!
            try await session.logIn(with: login, callback: callback) { _ in
                Issue.record("There is no account to prepare for.")
            }
        }
        #expect(session.token == "token")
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

    @Test func anAgreementFollowsTheAccount() async throws {
        let isSigned = OSAllocatedUnfairLock(initialState: false)
        let signed = #"[{"type": "data_processing", "version": "\#(DataAgreement.version)"}]"#
        let server = FakeServer { _ in
            .init(body: isSigned.withLock { $0 } ? signed : "[]")
        }
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let agreement = DataAgreement(session: server.makeSession(), preferences: preferences)

        try await agreement.sign()
        #expect(preferences.allowsDataProcessing)
        let body = try #require(server.requests.first?.body)
        #expect(body.contains("\"type\":\"data_processing\""))
        #expect(body.contains("\"version\":\"\(DataAgreement.version)\""))

        // Withdrawn on another device, then signed there again.
        try await agreement.load()
        #expect(!preferences.allowsDataProcessing)
        isSigned.withLock { $0 = true }
        try await agreement.load()
        #expect(preferences.allowsDataProcessing)

        try await agreement.withdraw()
        #expect(!preferences.allowsDataProcessing)
        #expect(server.requests.last?.path == "/v1/agreements/data_processing")
    }

    @Test func errorsShowWhatTheServiceSays() async throws {
        let server = FakeServer { _ in
            .init(status: 422, body: #"{"detail": "The audio could not be read."}"#)
        }
        let session = server.makeSession()

        await #expect(throws: ServiceError.refused("The audio could not be read.")) {
            try await session.request { try await $0.loadUsage() }
        }
    }

    @Test func theDailyLimitShowsItsResetInLocalTime() async throws {
        let server = FakeServer { _ in
            .init(status: 429, body: #"{"detail": "It resets at midnight UTC."}"#)
        }
        let session = server.makeSession()

        await #expect(throws: ServiceError.refused("The daily limit is reached. \(Usage.describeReset()).")) {
            try await session.request { try await $0.loadUsage() }
        }
    }
}
