import Foundation
import os
import Testing
@testable import Yap


struct KnowledgeSyncTests {
    /// Keeps one account's knowledge like the service does.
    private nonisolated final class Store: Sendable {
        let text: OSAllocatedUnfairLock<String>
        let isDown = OSAllocatedUnfairLock(initialState: false)
        let delay: TimeInterval

        init(_ text: String, delay: TimeInterval = 0) {
            self.text = OSAllocatedUnfairLock(initialState: text)
            self.delay = delay
        }

        func answer(_ request: FakeServer.ReceivedRequest) -> FakeServer.Reply {
            Thread.sleep(forTimeInterval: delay)

            if isDown.withLock({ $0 }) {
                return .init(status: 503)
            }

            if let new = try? JSONDecoder().decode([String: String].self, from: Data(request.body.utf8)) {
                text.withLock { $0 = new["knowledge"]! }
            }

            let reply = try! JSONEncoder().encode(["knowledge": text.withLock { $0 }])
            return .init(body: String(decoding: reply, as: UTF8.self))
        }
    }

    private let preferences = Preferences(defaults: UserDefaults(suiteName: UUID().uuidString)!)

    @Test(arguments: [
        // On this device, on the server, after the last sync, and what both have in the end.
        ("", "Zoe", "", "Zoe"),
        ("Zoe", "", "", "Zoe"),
        ("Zoe", "Zoe\nPriya", "Zoe", "Zoe\nPriya"),
        ("Zoe\nPriya", "Zoe", "Zoe", "Zoe\nPriya"),
        ("Zoe", "", "Zoe", ""),
        ("", "Zoe", "Zoe", ""),
        ("Zoe\nPriya", "Zoe\nNguyen", "Zoe", "Zoe\nNguyen\nPriya"),
        ("Priya", "Zoe", "", "Zoe\nPriya"),
    ])
    func bothSidesEndUpTheSame(local: String, remote: String, lastSynced: String, expected: String) async {
        let store = Store(remote)
        let sync = makeSync(store, local: local, lastSynced: lastSynced)
        await sync.sync()

        #expect(preferences.knowledge == expected)
        #expect(preferences.syncedKnowledge == expected)
        #expect(store.text.withLock { $0 } == expected)
    }

    @Test func anotherLoginGetsNothing() async {
        let store = Store("")
        let sync = makeSync(store, local: "Zoe", lastSynced: "")
        sync.token = "older token"
        await sync.sync()

        #expect(store.text.withLock { $0 } == "")
        #expect(preferences.syncedKnowledge == "")
    }

    @Test func aFailedSyncIsMadeUpFor() async {
        let store = Store("Zoe")
        store.isDown.withLock { $0 = true }
        let sync = makeSync(store, local: "Zoe\nPriya", lastSynced: "Zoe")
        await sync.sync()

        #expect(preferences.knowledge == "Zoe\nPriya")

        store.isDown.withLock { $0 = false }
        await sync.sync()

        #expect(store.text.withLock { $0 } == "Zoe\nPriya")
    }

    @Test func whatIsTypedDuringASyncIsSavedToo() async throws {
        let store = Store("", delay: 0.1)
        let server = FakeServer { store.answer($0) }
        let sync = makeSync(session: server.makeSession(), local: "Ngu", lastSynced: "")
        let syncing = Task { await sync.sync() }

        // While the first text is being saved.
        try await waitUntil { server.requests.count == 2 }
        preferences.knowledge = "Nguyen"
        await sync.sync()
        await syncing.value

        #expect(preferences.knowledge == "Nguyen")
        #expect(store.text.withLock { $0 } == "Nguyen")
    }

    // The late reply belongs to the login before.
    @Test func aNewLoginDuringASyncKeepsTheKnowledgeOnTheServer() async throws {
        let store = Store("Zoe", delay: 0.1)
        let server = FakeServer { store.answer($0) }
        let session = server.makeSession()
        let sync = makeSync(session: session, local: "Zoe\nPriya", lastSynced: "Zoe")
        let syncing = Task { await sync.sync() }

        // While the text is being saved.
        try await waitUntil { server.requests.count == 2 }
        preferences.knowledge = ""
        preferences.syncedKnowledge = ""
        session.logIn(token: "new token")
        sync.token = session.token
        await sync.sync()
        await syncing.value

        // Takes the token out of the keychain.
        await session.logOut()

        #expect(preferences.knowledge == "Zoe\nPriya")
        #expect(store.text.withLock { $0 } == "Zoe\nPriya")
    }

    @Test func tooMuchForOneTextStaysAsItIs() async {
        let store = Store(String(repeating: "a", count: 6000))
        let local = String(repeating: "b", count: 6000)
        let sync = makeSync(store, local: local, lastSynced: "")
        await sync.sync()

        #expect(preferences.knowledge == local)
        #expect(store.text.withLock { $0.first } == "a")
    }

    private func makeSync(_ store: Store, local: String, lastSynced: String) -> KnowledgeSync {
        makeSync(session: FakeServer { store.answer($0) }.makeSession(), local: local, lastSynced: lastSynced)
    }

    private func makeSync(session: Session, local: String, lastSynced: String) -> KnowledgeSync {
        preferences.knowledge = local
        preferences.syncedKnowledge = lastSynced
        let sync = KnowledgeSync(session: session, preferences: preferences)
        sync.token = session.token
        return sync
    }
}
