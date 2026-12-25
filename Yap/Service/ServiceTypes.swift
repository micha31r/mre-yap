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


nonisolated struct Instructions: Decodable, Equatable, Sendable {
    static let maximumLength = 10_000

    // Empty while the default applies.
    let instructions: String

    // Missing from servers that do not share the default with users.
    let defaultInstructions: String?
}


nonisolated struct CorrectionContext: Encodable, Equatable, Sendable {
    var app: String?
    var textBeforeCursor: String?
    var selectedText: String?
    var textAfterCursor: String?
    var vocabulary: [String] = []

    private static let maximumLength = 20_000

    init(vocabulary: [String]) {
        self.vocabulary = vocabulary
    }

    init(appName: String, surroundings: FocusedElement.Surroundings, vocabulary: [String]) {
        app = appName
        textBeforeCursor = surroundings.textBefore
        selectedText = String(surroundings.selectedText.unicodeScalars.prefix(Self.maximumLength))
        textAfterCursor = surroundings.textAfter
        self.vocabulary = vocabulary
    }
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


/// The service's `detail` is a sentence, or a list of the fields that broke a rule.
nonisolated enum ErrorReply {
    private struct Sentence: Decodable {
        let detail: String
    }

    private struct Problems: Decodable {
        struct Problem: Decodable {
            let msg: String
        }

        let detail: [Problem]
    }

    static func readMessage(from data: Data) -> String? {
        let decoder = JSONDecoder()

        if let sentence = try? decoder.decode(Sentence.self, from: data) {
            return sentence.detail
        }

        if let problems = try? decoder.decode(Problems.self, from: data) {
            return problems.detail.map(\.msg).joined(separator: " ")
        }

        return nil
    }
}
