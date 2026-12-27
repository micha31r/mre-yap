import Foundation


/// Keeps the custom knowledge the same on all devices of an account. Yap dictates with this
/// device's copy, so nothing here is reported as an error. The next sync makes up for it.
final class KnowledgeSync {
    // The login whose account the knowledge belongs to. Another one must never get it.
    var token: String?

    private let session: Session
    private let preferences: Preferences
    private var isSyncing = false
    private var isWanted = false
    private var waiting: Task<Void, any Error>?

    init(session: Session, preferences: Preferences) {
        self.session = session
        self.preferences = preferences
    }

    /// Syncs once the person stops typing.
    func syncSoon() {
        waiting?.cancel()
        waiting = Task {
            try await Task.sleep(for: .seconds(1))

            // From here on, more typing must not stop a text that is on its way.
            waiting = nil
            await sync()
        }
    }

    func sync() async {
        isWanted = true

        // Two at once would take each other's texts for changes on another device.
        guard !isSyncing else {
            return
        }

        isSyncing = true

        while isWanted {
            isWanted = false
            try? await exchange()
        }

        isSyncing = false
    }

    private func exchange() async throws {
        guard let token, token == session.token else {
            return
        }

        let remote = try await session.request { try await $0.loadKnowledge() }.knowledge

        // The person may have logged out while this waited, and in again.
        guard token == session.token else {
            return
        }

        let merged = Self.merge(preferences.knowledge, with: remote, lastSynced: preferences.syncedKnowledge)

        // Rather two different texts than one that lost its end.
        guard merged.count <= Preferences.longestKnowledge else {
            return
        }

        if preferences.knowledge != merged {
            preferences.knowledge = merged
        }

        if merged != remote {
            try await session.request { try await $0.saveKnowledge(merged) }
        }

        if token == session.token {
            preferences.syncedKnowledge = merged
        }
    }

    /// Takes the text that has changed. If both have, it keeps the lines of both.
    static func merge(_ local: String, with remote: String, lastSynced: String) -> String {
        if local == lastSynced || local == remote || local.isEmpty && lastSynced.isEmpty {
            return remote
        }

        if remote == lastSynced {
            return local
        }

        let remoteLines = remote.components(separatedBy: "\n")
        let newLines = local.components(separatedBy: "\n").filter { !remoteLines.contains($0) }
        return (remoteLines + newLines).joined(separator: "\n")
    }
}
