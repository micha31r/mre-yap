import Foundation


nonisolated struct Account: Decodable, Equatable, Sendable {
    let id: String
    let email: String

    /// Shows enough of the address to recognize it, such as jan*****@example.com.
    var maskedEmail: String {
        let nameLength = email.lastIndex(of: "@").map { email[..<$0].count } ?? 0
        return email.prefix(max(min(3, nameLength - 1), 0)) + "*****" + email.dropFirst(nameLength)
    }
}


nonisolated struct CreatedSession: Decodable, Sendable {
    let sessionToken: String
}


nonisolated struct SignedAgreement: Decodable, Sendable {
    let type: String
    let version: String
}


nonisolated struct Usage: Decodable, Equatable, Sendable {
    let audioMinutes: Double
    let audioMinutesLimit: Double
    let correctedCharacters: Double
    let correctedCharactersLimit: Double
}


nonisolated struct Instructions: Decodable {
    static let maximumLength = 10_000

    // Empty while the default applies.
    let instructions: String

    let defaultInstructions: String

    var applied: String {
        instructions.isEmpty ? defaultInstructions : instructions
    }
}


nonisolated struct Knowledge: Decodable {
    let knowledge: String
}


nonisolated struct CorrectionContext: Codable, Equatable, Sendable {
    var app = ""
    var textBeforeCursor = ""
    var selectedText = ""
    var textAfterCursor = ""
    var vocabulary: [String] = []
    var knowledge = ""
}


nonisolated struct CorrectionRequest: Encodable, Sendable {
    let transcripts: [String]
    let context: CorrectionContext
}


nonisolated struct Transcription: Decodable, Sendable {
    let transcript: String
}


nonisolated struct CorrectedText: Decodable, Sendable {
    let text: String
}


nonisolated struct ErrorReply: Decodable {
    let detail: String
}
