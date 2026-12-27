import Foundation


/// Whether the person allows Yap to send their dictations to other companies. An account
/// signs it once for all its devices.
struct DataAgreement {
    static let type = "data_processing"

    // Change it with the text on the AgreementPage, and Yap asks everybody again.
    static let version = "2026-12-27-3"

    let session: Session
    let preferences: Preferences

    /// Finds out whether the account signed or withdrew it on another device.
    func load() async throws {
        let agreements = try await session.request { try await $0.loadAgreements() }
        let isSigned = agreements.contains { $0.type == Self.type && $0.version == Self.version }
        preferences.signedVersion = isSigned ? Self.version : nil
    }

    func sign() async throws {
        try await session.request { try await $0.signAgreement(type: Self.type, version: Self.version) }
        preferences.signedVersion = Self.version
    }

    func withdraw() async throws {
        try await session.request { try await $0.withdrawAgreement(type: Self.type) }
        preferences.signedVersion = nil
    }
}


extension Preferences {
    // Without this, nothing is recorded or sent.
    var allowsDataProcessing: Bool {
        signedVersion == DataAgreement.version
    }
}
