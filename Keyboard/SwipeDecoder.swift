import CoreGraphics
import Foundation


/// Finds the word that a finger drew over the letter keys without lifting. The weights come from
/// trying out swipes that miss the keys at random.
nonisolated struct SwipeDecoder: Sendable {
    struct Candidate {
        let text: String

        // About how far the finger was from the word's keys, in key widths. Rare words cost more.
        let cost: Double
    }

    private struct Entry {
        let text: String
        let letters: [UInt8]

        // More for rare words.
        let rarity: Double
        let length: Double
    }

    private static let pointCount = 40

    // How far the ends may be from the middle of their keys, in key widths.
    private static let reach = 1.6

    private static let keys: [UInt8: CGPoint] = {
        var keys: [UInt8: CGPoint] = [:]

        for (row, letters) in KeyLayout.letters.enumerated() {
            for (column, letter) in letters.utf8.enumerated() {
                keys[letter] = CGPoint(x: Double(column) + Double(10 - letters.utf8.count) / 2 + 0.5, y: Double(row))
            }
        }

        return keys
    }()

    private var entries: [UInt8: [Entry]] = [:]

    /// - Parameter words: The most common first.
    /// - Parameter firstRank: How many words are more common than all of these.
    init(words: some Sequence<String>, firstRank: Int = 0) {
        for (rank, word) in zip(firstRank..., words) {
            let letters = Self.readLetters(word)

            // A single letter is a tap.
            guard letters.count > 1, letters.allSatisfy({ Self.keys[$0] != nil }) else {
                continue
            }

            let entry = Entry(
                text: word,
                letters: letters,
                rarity: log(Double(rank + 20) / 20),
                length: Self.measure(letters.map { Self.keys[$0]! })
            )
            entries[letters[0], default: []].append(entry)
        }
    }

    /// - Parameter path: Where the finger went. Keys are one wide and one high, and the middle
    ///   of the q is at 0.5, 0.
    /// - Parameter expected: The words that often come next.
    func decode(_ path: [CGPoint], expected: Set<String> = []) -> [Candidate] {
        guard let start = path.first, let end = path.last else {
            return []
        }

        let drawn = Self.resample(path)
        let drawnLength = Self.measure(path)
        var best: [Candidate] = []

        for (letter, words) in entries where Self.measureDistance(start, Self.keys[letter]!) < Self.reach {
            for word in words {
                let lastKey = Self.keys[word.letters.last!]!

                // Skips most words before the expensive comparison.
                guard Self.measureDistance(end, lastKey) < Self.reach,
                      abs(word.length - drawnLength) < 1.5 + 0.45 * max(word.length, drawnLength) else {
                    continue
                }

                let ideal = Self.resample(word.letters.map { Self.keys[$0]! })
                let miss = Self.compare(drawn, with: ideal)
                let wrongLength = abs(word.length - drawnLength) / (1 + word.length)
                let cost = miss + 0.03 * word.rarity + 0.3 * wrongLength - (expected.contains(word.text) ? 0.1 : 0)
                best.append(Candidate(text: word.text, cost: cost))
            }
        }

        return best.sorted { $0.cost < $1.cost }
    }

    /// Returns how far apart two paths are on average, where a large distance counts more than
    /// several small ones. Fingers cut corners, so each point is compared with the nearest one a
    /// little before or after.
    private static func compare(_ drawn: [CGPoint], with ideal: [CGPoint]) -> Double {
        var total = 0.0

        for index in drawn.indices {
            let nearby = max(index - 2, 0)...min(index + 2, pointCount - 1)
            let toIdeal = nearby.map { measureDistance(drawn[index], ideal[$0]) }.min()!
            let toDrawn = nearby.map { measureDistance(ideal[index], drawn[$0]) }.min()!

            // The ends say the most, because a finger starts and stops there with care.
            let isEnd = index < 2 || index >= pointCount - 2
            total += (toIdeal * toIdeal + toDrawn * toDrawn) * (isEnd ? 3 : 1)
        }

        return sqrt(total / Double(2 * (pointCount + 8)))
    }

    /// Returns points at even distances along the path.
    private static func resample(_ path: [CGPoint]) -> [CGPoint] {
        let step = measure(path) / Double(pointCount - 1)

        guard step > 0 else {
            return Array(repeating: path[0], count: pointCount)
        }

        var points = [path[0]]
        var walked = 0.0

        for (from, to) in zip(path, path.dropFirst()) {
            let length = measureDistance(from, to)

            while points.count < pointCount, Double(points.count) * step <= walked + length {
                let part = length == 0 ? 0 : (Double(points.count) * step - walked) / length
                points.append(CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part))
            }

            walked += length
        }

        while points.count < pointCount {
            points.append(path.last!)
        }

        return points
    }

    static func measure(_ path: [CGPoint]) -> Double {
        zip(path, path.dropFirst()).reduce(0) { $0 + measureDistance($1.0, $1.1) }
    }

    private static func measureDistance(_ point: CGPoint, _ other: CGPoint) -> Double {
        hypot(point.x - other.x, point.y - other.y)
    }

    // A finger stays on a key for a double letter, and skips apostrophes.
    private static func readLetters(_ word: String) -> [UInt8] {
        var letters: [UInt8] = []

        for letter in word.lowercased().utf8 where letter != UInt8(ascii: "'") && letter != letters.last {
            letters.append(letter)
        }

        return letters
    }
}
