import SwiftUI


/// How loud the voice was. The levels arrive in groups, because iOS hands out the sound of
/// a tenth of a second at once, and are shown one after the other.
struct LevelTrack {
    private var levels = LevelBars.emptyLevels
    private var groupDate = Date.distantPast

    mutating func add(_ group: [Float], at date: Date = .now) {
        if group.isEmpty {
            return
        }

        levels = levels.suffix(LevelBars.emptyLevels.count) + group
        groupDate = date
    }

    func readLevels(at date: Date) -> [Float] {
        let groupLength = levels.count - LevelBars.emptyLevels.count
        let shownLength = date.timeIntervalSince(groupDate) * SampleReader.levelsPerSecond
        let start = Int(min(max(shownLength, 0), Double(groupLength)))
        return Array(levels[start..<start + LevelBars.emptyLevels.count])
    }
}


struct LevelTrackBars: View {
    let track: LevelTrack

    var body: some View {
        TimelineView(.animation) { timeline in
            LevelBars(levels: track.readLevels(at: timeline.date))
        }
        .foregroundStyle(Color.faded)
    }
}
