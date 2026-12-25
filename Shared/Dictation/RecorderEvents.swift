import Foundation


nonisolated enum RecorderEvent: Sendable {
    // How loud the voice is, from 0 to 1.
    case level(Float)

    case piece(Data)
}


typealias RecorderEvents = AsyncThrowingStream<RecorderEvent, Error>


nonisolated enum RecorderError: LocalizedError {
    case noMicrophone
    case microphoneFailed

    var errorDescription: String? {
        switch self {
        case .noMicrophone:
            "No microphone was found."
        case .microphoneFailed:
            "The microphone could not be started."
        }
    }
}


/// Turns the samples of one recording into its events.
nonisolated final class SampleReader {
    private var cutter = PieceCutter()
    private let continuation: RecorderEvents.Continuation

    init(continuation: RecorderEvents.Continuation) {
        self.continuation = continuation
    }

    func add(_ samples: [Float]) {
        if samples.isEmpty {
            return
        }

        continuation.yield(.level(measureLevel(samples)))

        if let piece = cutter.add(samples) {
            send(piece)
        }
    }

    func finish() {
        if let lastPiece = cutter.finish() {
            send(lastPiece)
        }

        continuation.finish()
    }

    private func send(_ piece: [Float]) {
        do {
            continuation.yield(.piece(try AudioEncoder.encode(piece)))
        } catch {
            continuation.finish(throwing: error)
        }
    }

    // Speech is mostly between -50 and -10 decibels.
    private func measureLevel(_ samples: [Float]) -> Float {
        let meanSquare = samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)
        let decibels = 10 * log10(max(meanSquare, 1e-10))
        return min(max((decibels + 50) / 40, 0), 1)
    }
}
