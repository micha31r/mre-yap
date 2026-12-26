import Testing
@testable import Yap


struct SampleReaderTests {
    @Test(arguments: [(170, 1), (1600, 9), (40, 1)])
    func levelsComeAsOftenWithLongBuffers(sampleCount: Int, levelCount: Int) async throws {
        let (events, continuation) = RecorderEvents.makeStream()
        let reader = SampleReader(continuation: continuation)
        reader.add([Float](repeating: 1, count: sampleCount))

        for try await case .levels(let levels) in events {
            #expect(levels == [Float](repeating: 1, count: levelCount))
            return
        }
    }
}
