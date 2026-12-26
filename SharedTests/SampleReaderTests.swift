import Testing
@testable import Yap


struct SampleReaderTests {
    @Test(arguments: [170, 1600])
    func levelsComeAsOftenWithAnyBuffers(sampleCount: Int) async throws {
        let (events, continuation) = RecorderEvents.makeStream()
        let reader = SampleReader(continuation: continuation)

        for _ in 0..<(PieceCutter.sampleRate / sampleCount) {
            reader.add([Float](repeating: 1, count: sampleCount))
        }

        reader.finish()
        var levels: [Float] = []

        for try await case .levels(let newLevels) in events {
            levels += newLevels
        }

        // The last buffer of 170 samples leaves the second a little short.
        #expect(SampleReader.levelsPerSecond - 1...SampleReader.levelsPerSecond ~= levels.count)
        #expect(levels.allSatisfy { $0 == 1 })
    }
}
