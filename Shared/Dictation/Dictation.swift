import Foundation


/// One recording and its transcripts. It keeps the audio, so a failed piece can be
/// sent again.
final class Dictation {
    struct Result: Equatable {
        let text: String
        let isCorrected: Bool
    }

    let startTime = ContinuousClock.now

    private let session: Session
    private let vocabulary: [String]
    private let knowledge: String
    private let preferences: Preferences
    private var audioPieces: [Data] = []
    private var transcriptions: [Task<String, Error>] = []
    private var isCancelled = false

    init(session: Session, preferences: Preferences) {
        self.session = session
        self.preferences = preferences
        vocabulary = preferences.vocabulary
        knowledge = preferences.knowledge

        // Wakes the server while the person speaks, so the first piece does not wait.
        Task { try? await session.request { try await $0.loadUsage() } }
    }

    func add(_ audio: Data) {
        // The recorder still hands over its last piece after a dictation is cancelled.
        if isCancelled {
            return
        }

        audioPieces.append(audio)
        transcriptions.append(transcribe(audio))
    }

    func readTranscripts() async throws -> [String] {
        var transcripts: [String] = []

        for transcription in transcriptions {
            transcripts.append(try await transcription.value)
        }

        return transcripts.filter { !$0.isEmpty }
    }

    /// Returns what was heard when the service cannot correct it, and nil when nothing
    /// was said.
    func correct(_ transcripts: [String], in context: CorrectionContext) async throws -> Result? {
        if transcripts.isEmpty {
            return nil
        }

        var context = context
        context.vocabulary = vocabulary
        context.knowledge = knowledge

        do {
            let text = try await session.request { [context, preferences] service in
                try await service.correct(
                    transcripts,
                    context: context,
                    sharesStatistics: preferences.sharesStatistics
                )
            }
            return text.isEmpty ? nil : Result(text: text, isCorrected: true)
        } catch is ServiceError {
            return Result(text: transcripts.joined(separator: " "), isCorrected: false)
        }
    }

    func retryFailedPieces() async {
        for (index, audio) in audioPieces.enumerated() {
            if case .failure = await transcriptions[index].result {
                transcriptions[index] = transcribe(audio)
            }
        }
    }

    func cancel() {
        isCancelled = true

        for transcription in transcriptions {
            transcription.cancel()
        }
    }

    private func transcribe(_ audio: Data) -> Task<String, Error> {
        Task { [session, vocabulary, preferences] in
            try await session.request { service in
                try await service.transcribe(
                    audio,
                    vocabulary: vocabulary,
                    sharesStatistics: preferences.sharesStatistics
                )
            }
        }
    }
}
