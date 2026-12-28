import Foundation


/// Tells the service how the app is used, unless the person turned this off.
struct UsageStatistics {
    static let explanation = "Helps improve Yap. Never includes your recordings or text."

    let session: Session
    let preferences: Preferences

    /// Never keeps anyone waiting. An event that cannot be sent is lost.
    func record(_ event: AppEvent) {
        guard session.isLoggedIn && preferences.sharesStatistics else {
            return
        }

        #if os(iOS)
        // The AgreementPage has the switch for it, so the person has seen it by then.
        guard preferences.allowsDataProcessing else {
            return
        }
        #endif

        Task { try? await session.request { try await $0.record(event) } }
    }

    #if os(iOS)
    /// Records once for each device that the keyboard is on.
    func countKeyboard() {
        if preferences.sharesStatistics && !preferences.hasCountedKeyboard {
            preferences.hasCountedKeyboard = true
            record(AppEvent(name: .keyboardTurnedOn))
        }
    }
    #endif
}
