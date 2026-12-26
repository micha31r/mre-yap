import Foundation


/// What this device keeps about the person who uses Yap.
struct PersonalData {
    let preferences: Preferences
    let recentTexts: RecentTexts

    // A dictation can hold a text, or a recording to send again.
    let discardDictation: () -> Void

    func delete() {
        discardDictation()
        recentTexts.deleteAll()
        preferences.deletePersonalData()
    }

    /// Deletes what another account has left, and remembers this one.
    func handOver(to account: Account) {
        if let lastID = preferences.accountID, lastID != account.id {
            delete()
        }

        preferences.accountID = account.id
    }
}
