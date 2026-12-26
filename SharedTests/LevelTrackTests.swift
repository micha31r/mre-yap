import Foundation
import Testing
@testable import Yap


struct LevelTrackTests {
    @Test func aGroupIsShownOneLevelAfterTheOther() {
        var track = LevelTrack()
        #expect(track.readLevels(at: .now) == LevelBars.emptyLevels)

        let date = Date.now
        track.add([0.1, 0.2, 0.3], at: date)
        #expect(track.readLevels(at: date).suffix(2) == [0, 0])
        #expect(track.readLevels(at: date + 1.5 / Double(SampleReader.levelsPerSecond)).suffix(2) == [0, 0.1])
        #expect(track.readLevels(at: date + 1).suffix(4) == [0, 0.1, 0.2, 0.3])

        track.add([], at: date + 1)
        track.add([0.4], at: date + 1)
        #expect(track.readLevels(at: date + 1).suffix(2) == [0.2, 0.3])
        #expect(track.readLevels(at: date + 2).suffix(2) == [0.3, 0.4])
    }
}
