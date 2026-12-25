import Foundation


/// One recording and its transcripts. It keeps the audio, so a failed piece can be
/// sent again.
final class Dictation {
    typealias Transcribe = (Data) async throws -> String

    let startTime = ContinuousClock.now

    // Set when the person lets go of the hotkey.
    var focus: Task<FocusedElement?, Never>?

    private var audioPieces: [Data] = []
    private var transcriptions: [Task<String, Error>] = []

    func add(_ audio: Data, transcribe: @escaping Transcribe) {
        audioPieces.append(audio)
        transcriptions.append(Task { try await transcribe(audio) })
    }

    func readTranscripts() async throws -> [String] {
        var transcripts: [String] = []

        for transcription in transcriptions {
            transcripts.append(try await transcription.value)
        }

        return transcripts
    }

    func retryFailedPieces(transcribe: @escaping Transcribe) async {
        for (index, audio) in audioPieces.enumerated() {
            if case .failure = await transcriptions[index].result {
                transcriptions[index] = Task { try await transcribe(audio) }
            }
        }
    }

    func cancel() {
        for transcription in transcriptions {
            transcription.cancel()
        }
    }
}
