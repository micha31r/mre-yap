import Foundation
import Observation


nonisolated struct RecentText: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date.now
    let text: String
    let isCorrected: Bool

    var summary: String {
        let time = date.formatted(
            date: Calendar.current.isDateInToday(date) ? .omitted : .abbreviated,
            time: .shortened
        )
        return isCorrected ? time : "\(time), not corrected"
    }
}


/// The latest texts, newest first.
@Observable
final class RecentTexts {
    private(set) var texts: [RecentText]

    // Nil keeps the texts only in memory.
    private let file: URL?

    private let maximumCount: Int

    init(maximumCount: Int = 100, file: URL? = nil) {
        self.maximumCount = maximumCount
        self.file = file
        let saved = file.flatMap { try? Data(contentsOf: $0) }
        texts = saved.flatMap { try? JSONDecoder().decode([RecentText].self, from: $0) } ?? []
    }

    func add(_ result: Dictation.Result) {
        let text = RecentText(text: result.text, isCorrected: result.isCorrected)
        texts = Array(([text] + texts).prefix(maximumCount))
        save()
    }

    func delete(_ text: RecentText) {
        texts.removeAll { $0.id == text.id }
        save()
    }

    func deleteAll() {
        texts = []
        save()
    }

    private func save() {
        if let file {
            try? JSONEncoder().encode(texts).write(to: file, options: .atomic)
        }
    }
}
