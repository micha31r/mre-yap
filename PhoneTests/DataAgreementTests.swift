import Foundation
import os
import Testing
@testable import Yap


struct DataAgreementTests {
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

    @Test func nothingIsRecordedBeforeItIsSigned() async throws {
        let server = FakeServer { _ in .init() }
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let statistics = UsageStatistics(session: server.makeSession(), preferences: preferences)

        statistics.record(AppEvent(name: .opened))
        preferences.signedVersion = DataAgreement.version
        statistics.record(AppEvent(name: .dictationCancelled))

        try await waitUntil { server.requests.count == 1 }
        #expect(server.requests.first?.body.contains("dictation.cancelled") == true)
    }

    @Test func theKeyboardIsCountedOnce() async throws {
        let server = FakeServer { _ in .init() }
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let statistics = UsageStatistics(session: server.makeSession(), preferences: preferences)
        preferences.signedVersion = DataAgreement.version

        preferences.sharesStatistics = false
        statistics.countKeyboard()
        preferences.sharesStatistics = true
        statistics.countKeyboard()
        statistics.countKeyboard()

        try await waitUntil { server.requests.count == 1 }
        #expect(server.requests.first?.body.contains("keyboard.turned_on") == true)
        #expect(preferences.hasCountedKeyboard)
    }
}
