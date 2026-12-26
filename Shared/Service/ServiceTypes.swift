import Foundation


nonisolated struct Account: Decodable, Equatable, Sendable {
    let email: String
}


nonisolated struct CreatedSession: Decodable, Sendable {
    let sessionToken: String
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
