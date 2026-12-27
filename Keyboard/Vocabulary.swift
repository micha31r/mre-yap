import Foundation


/// The common words, and which ones often follow each other.
nonisolated struct Vocabulary: Sendable {
    private struct Word {
        // Without capitals and apostrophes, which people leave out.
        let typed: String
        let text: String
    }

    // From the most to the least common.
    private var words: [Word] = []
    private var commonWords: Set<String> = []

    private(set) var swipes = SwipeDecoder(words: [])

    // By a word, or by two with a space between them. "^" is the start of a sentence.
    private var followers: [String: [String]] = [:]

    init() {}

    init(bundle: Bundle) {
        let file = bundle.url(forResource: "Words", withExtension: "txt")
        self.init(text: file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
    }

    init(text: String) {
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            let word = String(parts[0])

            if parts.count > 1 {
                followers[word] = parts[1].split(separator: " ").map(String.init)
            }

            if word != "^" && !word.contains(" ") {
                words.append(Word(typed: Self.simplify(word), text: word))
            }
        }

        commonWords = Set(words.prefix(500).map(\.text))
        swipes = SwipeDecoder(words: words.map(\.text))
    }

    func isCommon(_ word: String) -> Bool {
        commonWords.contains(word)
    }

    /// Returns the most common words that start like this, but are longer.
    func complete(_ start: String, count: Int) -> [String] {
        let typed = Self.simplify(start)
        return Array(
            words.lazy
                .filter { $0.typed.utf8.count > typed.utf8.count && $0.typed.utf8.starts(with: typed.utf8) }
                .prefix(count)
                .map(\.text)
        )
    }

    /// Returns what often comes after a text that ends with a space, or starts one.
    func predictNextWords(after text: String) -> [String] {
        guard text.last?.isWhitespace ?? true else {
            return []
        }

        let sentence = text.split(omittingEmptySubsequences: false) { ".!?\n".contains($0) }.last ?? ""
        let words = ["^"] + sentence.split(separator: " ").suffix(2).map { word in
            followers[String(word)] == nil ? word.lowercased() : String(word)
        }
        let pair = words.suffix(2).joined(separator: " ")
        let candidates = (followers[pair] ?? []) + (followers[words.last!] ?? [])
        var isNew: Set<String> = []
        return Array(candidates.filter { isNew.insert($0).inserted }.prefix(3))
    }

    private static func simplify(_ word: String) -> String {
        word.lowercased().filter { $0 != "'" }
    }
}
