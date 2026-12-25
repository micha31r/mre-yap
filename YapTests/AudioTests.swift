import AVFoundation
import Testing
@testable import Yap


struct AudioTests {
    @Test func piecesOverlapAndKeepEverySample() {
        var cutter = PieceCutter(pieceLength: 10, overlapLength: 3)
        #expect(cutter.add([0, 1, 2, 3, 4, 5]) == nil)
        #expect(cutter.add([6, 7, 8, 9]) == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
        #expect(cutter.add([10]) == nil)
        #expect(cutter.finish() == [7, 8, 9, 10])
    }

    @Test func theOverlapAloneIsNotAPiece() {
        var cutter = PieceCutter(pieceLength: 4, overlapLength: 2)
        _ = cutter.add([0, 1, 2, 3])
        #expect(cutter.finish() == nil)
    }

    @Test func aFullPieceIsAPlayableFileUnderTheServiceLimit() throws {
        let sampleCount = 300 * PieceCutter.sampleRate
        let samples = (0..<sampleCount).map { index in
            Float.random(in: -0.3...0.3) * sin(Float(index) / 20)
        }
        let audio = try AudioEncoder.encode(samples)
        #expect(audio.count < 4_500_000)

        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
        try audio.write(to: url)

        defer {
            try? FileManager.default.removeItem(at: url)
        }

        let file = try AVAudioFile(forReading: url)
        let seconds = Double(file.length) / file.processingFormat.sampleRate
        #expect(abs(seconds - 300) < 0.5)
    }
}
