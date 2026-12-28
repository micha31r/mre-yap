import Foundation
import Observation


struct Emoji {
    let text: String
    let hasSkinTones: Bool

    // What it can be found by.
    let words: [Substring]

    /// Returns the emoji in each skin tone, from light to dark.
    var skinTones: [String] {
        guard hasSkinTones, let first = text.unicodeScalars.first else {
            return []
        }

        // The tone takes the place of the mark that asks for the colored form.
        let rest = text.unicodeScalars.dropFirst()
        let end = rest.first == "\u{FE0F}" ? rest.dropFirst() : rest
        return (0x1F3FB...0x1F3FF as ClosedRange<UInt32>).compactMap(Unicode.Scalar.init).map { tone in
            String(String.UnicodeScalarView([first, tone] + end))
        }
    }
}


struct EmojiGroup {
    let name: String
    var emoji: [Emoji] = []

    static let recentName = "Recently used"

    var icon: String {
        switch name {
        case Self.recentName: "clock"
        case "Smileys & People": "face.smiling"
        case "Animals & Nature": "pawprint"
        case "Food & Drink": "fork.knife"
        case "Activity": "soccerball"
        case "Travel & Places": "car"
        case "Objects": "lightbulb"
        case "Symbols": "heart"
        default: "flag"
        }
    }
}


@Observable
final class EmojiPicker {
    // With the ones used recently at first. They stay in place while the emoji show.
    private(set) var groups: [EmojiGroup] = []

    // Nil when nothing is searched.
    private(set) var query: String?
    private(set) var results: [Emoji] = []

    var hasNoResults: Bool {
        results.isEmpty && !(query ?? "").allSatisfy(\.isWhitespace)
    }

    @ObservationIgnored private var allGroups: [EmojiGroup] = []
    @ObservationIgnored private let bundle: Bundle
    @ObservationIgnored private let defaults: UserDefaults

    private static let mostRecent = 32

    // The skin tone that was last chosen for an emoji.
    private var chosenTones: [String: String] {
        didSet {
            defaults.set(chosenTones, forKey: "emojiTones")
        }
    }

    init(bundle: Bundle = .main, defaults: UserDefaults = .standard) {
        self.bundle = bundle
        self.defaults = defaults
        chosenTones = defaults.dictionary(forKey: "emojiTones") as? [String: String] ?? [:]
    }

    func open() {
        if allGroups.isEmpty, let file = bundle.url(forResource: "Emoji", withExtension: "txt") {
            allGroups = Self.readGroups((try? String(contentsOf: file, encoding: .utf8)) ?? "")
        }

        let recent = defaults.stringArray(forKey: "recentEmoji") ?? []
        let known = Dictionary(allGroups.flatMap(\.emoji).map { ($0.text, $0) }) { first, _ in first }
        let recentGroup = EmojiGroup(name: EmojiGroup.recentName, emoji: recent.compactMap { known[$0] })
        groups = (recentGroup.emoji.isEmpty ? [] : [recentGroup]) + allGroups
        query = nil
    }

    static func readGroups(_ text: String) -> [EmojiGroup] {
        var groups: [EmojiGroup] = []

        for line in text.split(separator: "\n") where !line.hasPrefix("#\u{20}") {
            if line.hasPrefix("=") {
                groups.append(EmojiGroup(name: String(line.dropFirst())))
                continue
            }

            let parts = line.split(separator: "\t")
            let hasSkinTones = parts[0].hasSuffix("+")
            groups[groups.count - 1].emoji.append(
                Emoji(
                    text: String(hasSkinTones ? parts[0].dropLast() : parts[0]),
                    hasSkinTones: hasSkinTones,
                    words: parts[1].split(separator: " ")
                )
            )
        }

        return groups
    }

    /// Returns the emoji in the skin tone that was last chosen for it.
    func applyTone(to emoji: Emoji) -> String {
        chosenTones[emoji.text] ?? emoji.text
    }

    /// Remembers what was picked: the emoji, or one of its skin tones.
    func remember(_ picked: String, of emoji: Emoji) {
        if emoji.hasSkinTones {
            chosenTones[emoji.text] = picked == emoji.text ? nil : picked
        }

        let others = (defaults.stringArray(forKey: "recentEmoji") ?? []).filter { $0 != emoji.text }
        defaults.set(Array(([emoji.text] + others).prefix(Self.mostRecent)), forKey: "recentEmoji")
    }

    func startSearch() {
        search("")
    }

    func stopSearch() {
        query = nil
    }

    /// Types into the search instead of the text box.
    func press(_ key: Key) {
        switch key {
        case .character(let character):
            search((query ?? "") + character)
        case .space:
            search((query ?? "") + " ")
        case .delete:
            search(String((query ?? "").dropLast()))
        case .enter, .keys:
            open()
        case .shift, .nextKeyboard:
            break
        }
    }

    private func search(_ query: String) {
        self.query = query
        let typedWords = query.split(separator: " ")
        var matches: [(emoji: Emoji, place: Int)] = []

        for emoji in allGroups.lazy.flatMap(\.emoji) where !typedWords.isEmpty {
            let places = typedWords.map { typed in emoji.words.firstIndex { $0.hasPrefix(typed) } }

            if !places.contains(nil) {
                matches.append((emoji, places.compactMap(\.self).max()!))
            }
        }

        // The words of the name are first, so an early match fits better.
        results = matches.enumerated()
            .sorted { ($0.element.place, $0.offset) < ($1.element.place, $1.offset) }
            .prefix(40)
            .map(\.element.emoji)
    }
}
