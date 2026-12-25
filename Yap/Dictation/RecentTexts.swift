import Observation


/// The latest texts, kept only in memory.
@Observable
final class RecentTexts {
    private(set) var texts: [String] = []

    private static let maximumCount = 10

    func add(_ text: String) {
        texts.insert(text, at: 0)
        texts = Array(texts.prefix(Self.maximumCount))
    }
}
