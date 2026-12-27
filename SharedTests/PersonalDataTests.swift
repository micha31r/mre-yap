import Foundation
import os
import Testing
@testable import Yap


struct PersonalDataTests {
    private final class Dictations {
        var discardedCount = 0
    }

    private let defaults = UserDefaults(suiteName: UUID().uuidString)!
    private let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let dictations = Dictations()

    @Test func loggingOutDeletesWhatIsAboutThePerson() {
        defaults.set("Old term", forKey: "vocabularyText")
        let personalData = makePersonalData(accountID: "1")
        personalData.preferences.theme = .dark
        personalData.preferences.usesNearbyText = false
        personalData.delete()

        expectNothingIsLeft()
        #expect(defaults.string(forKey: "vocabularyText") == nil)
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.accountID == nil)
        #expect(preferences.theme == .dark)
        #expect(!preferences.usesNearbyText)
    }

    @Test func theSameAccountFindsEverythingAgain() {
        makePersonalData(accountID: "1").handOver(to: Account(id: "1", email: "new@example.com"))
        expectEverythingIsThere(accountID: "1")
    }

    @Test func anotherAccountFindsNothing() {
        makePersonalData(accountID: "1").handOver(to: Account(id: "2", email: "jane@example.com"))
        expectNothingIsLeft()
        #expect(Preferences(defaults: defaults).accountID == "2")
    }

    // Somebody who was logged in before Yap remembered the account.
    @Test func loadingTheFirstAccountKeepsEverything() async {
        let server = FakeServer { request in
            request.path == "/v1/account" ? .init(body: #"{"id": "1", "email": "jane@example.com"}"#) : Self.usage
        }
        let status = AccountStatus(session: server.makeSession(), personalData: makePersonalData(accountID: nil))
        await status.load()

        #expect(status.account?.id == "1")
        expectEverythingIsThere(accountID: "1")
    }

    @Test func nothingIsDeletedWhenTheAccountCannotBeLoaded() async {
        let server = FakeServer { request in
            request.path == "/v1/account" ? .init(status: 503) : Self.usage
        }
        let session = server.makeSession()
        let personalData = makePersonalData(accountID: "1")
        await AccountStatus(session: session, personalData: personalData).load()

        #expect(session.isLoggedIn)
        expectEverythingIsThere(accountID: "1")
    }

    @Test func theKnowledgeOfOneAccountNeverReachesAnother() async {
        let server = FakeServer { request in
            switch request.path {
            case "/v1/account": .init(body: #"{"id": "2", "email": "jo@example.com"}"#)
            case "/v1/knowledge": .init(body: #"{"knowledge": "Hobart"}"#)
            default: Self.usage
            }
        }
        let personalData = makePersonalData(accountID: "1")
        await AccountStatus(session: server.makeSession(), personalData: personalData).load()

        #expect(personalData.preferences.knowledge == "Hobart")
        #expect(!server.requests.contains { $0.body.contains("Nguyen") })
    }

    @Test func aLateReplyForAnotherLoginDeletesNothing() async throws {
        let isWaiting = OSAllocatedUnfairLock(initialState: true)
        let server = FakeServer { request in
            while isWaiting.withLock({ $0 }) {
                Thread.sleep(forTimeInterval: 0.01)
            }

            return request.path == "/v1/account"
                ? .init(body: #"{"id": "2", "email": "jo@example.com"}"#)
                : Self.usage
        }
        let session = server.makeSession()
        let status = AccountStatus(session: session, personalData: makePersonalData(accountID: "1"))
        let loading = Task { await status.load() }
        try await waitUntil { !server.requests.isEmpty }
        session.changeServer(to: URL(string: "https://other.test")!)
        isWaiting.withLock { $0 = false }
        await loading.value

        #expect(status.account == nil)
        expectEverythingIsThere(accountID: "1")
    }

    private nonisolated static let usage = FakeServer.Reply(body: """
        {"audio_minutes": 1, "audio_minutes_limit": 120, "corrected_characters": 1, "corrected_characters_limit": 9}
        """)

    private func makePersonalData(accountID: String?) -> PersonalData {
        let preferences = Preferences(defaults: defaults)
        preferences.accountID = accountID
        preferences.knowledge = "Nguyen"
        preferences.syncedKnowledge = "Nguyen"
        preferences.contactNames = ["Kate Bell"]
        let recentTexts = RecentTexts(file: file)
        recentTexts.add(Dictation.Result(text: "Hi.", isCorrected: true))
        return PersonalData(preferences: preferences, recentTexts: recentTexts) {
            dictations.discardedCount += 1
        }
    }

    // These read what is saved, as the app does when it opens again.
    private func expectEverythingIsThere(accountID: String) {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.accountID == accountID)
        #expect(preferences.vocabulary == ["Nguyen", "Kate Bell"])
        #expect(RecentTexts(file: file).texts.map(\.text) == ["Hi."])
        #expect(dictations.discardedCount == 0)
    }

    private func expectNothingIsLeft() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.knowledge.isEmpty)
        #expect(preferences.syncedKnowledge.isEmpty)
        #expect(preferences.contactNames.isEmpty)
        #expect(RecentTexts(file: file).texts.isEmpty)
        #expect(dictations.discardedCount == 1)
    }
}
