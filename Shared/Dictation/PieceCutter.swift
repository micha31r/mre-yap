/// Cuts a recording into overlapping pieces while it is still being recorded.
nonisolated struct PieceCutter {
    static let sampleRate = 16_000

    let pieceLength: Int
    let overlapLength: Int

    private var samples: [Float] = []
    private var hasNewSamples = false

    // Five minutes stays well under the 4.5 MB that the service accepts in one request.
    // A word at a cut is whole in one of the two pieces that share it.
    init(pieceLength: Int = 300 * sampleRate, overlapLength: Int = sampleRate * 3 / 2) {
        self.pieceLength = pieceLength
        self.overlapLength = overlapLength
    }

    mutating func add(_ newSamples: [Float]) -> [Float]? {
        samples += newSamples
        hasNewSamples = hasNewSamples || !newSamples.isEmpty

        if samples.count < pieceLength {
            return nil
        }

        let piece = samples
        samples = Array(piece.suffix(overlapLength))
        hasNewSamples = false
        return piece
    }

    /// Returns the last piece, or nil if an earlier piece already has all the audio.
    mutating func finish() -> [Float]? {
        let lastPiece = hasNewSamples ? samples : nil
        samples = []
        hasNewSamples = false
        return lastPiece
    }
}
