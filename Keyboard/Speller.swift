import UIKit


/// Finds what a misspelled word was meant to be.
struct Speller {
    // The names in the person's contacts and the text replacements of iOS, by what is typed.
    var lexicon: [String: String] = [:]

    private let checker = UITextChecker()
    private let language = Self.findLanguage()

    // The checker takes these for right, or does not find what they were meant to be.
    private static let knownMistakes = [
        "i": "I", "im": "I'm", "ive": "I've", "hes": "he's", "shes": "she's", "thats": "that's",
        "whats": "what's", "wheres": "where's", "heres": "here's", "theres": "there's",
        "cant": "can't", "wont": "won't", "alot": "a lot",
    ]

    // The checker does not say how common its guesses are.
    private static let commonWords = Set("""
        a about after again all also always am an and any are as ask at away back bad be because been \
        before being best better big both but by call came can come could day did do does done down each \
        even every feel few find first for from get give go going good got great had happened happy has have he hello \
        help her here him his home hope how I if in into is it just keep know last later let like little \
        long look love made make many maybe me mean more morning most much must my need never new next \
        nice night no not now of off ok old on one only or other our out over people place please put \
        really right said same say see send she should show so some something soon sorry still such sure \
        take talk tell than thank thanks that the their them then there these they thing think this those \
        time to today tomorrow tonight too try two under until up us use very wait want was way we week \
        well went were what when where which while who why will wish with word work world would write \
        yeah year yes yesterday yet you your
        """.split(separator: " ").map(String.init))

    /// Returns the best correction first, or nothing if the word is right.
    func correct(_ word: String) -> [String] {
        let typedWord = word.lowercased()

        if checker.ignoredWords?.contains(word) == true || UITextChecker.hasLearnedWord(word) {
            return []
        }

        if let correction = Self.knownMistakes[typedWord] {
            return correction == word ? [] : [Self.copyCapital(of: word, to: correction)]
        }

        let entry = lexicon[typedWord]

        // A name can also be another word, such as "will", but a replacement is always meant.
        if let entry, entry.lowercased() != typedWord {
            return [entry]
        }

        let range = NSRange(location: 0, length: word.utf16.count)
        let mistake = checker.rangeOfMisspelledWord(
            in: word, range: range, startingAt: 0, wrap: false, language: language
        )

        guard mistake.location != NSNotFound else {
            return []
        }

        if let entry {
            return entry == word ? [] : [entry]
        }

        let guesses = (checker.guesses(forWordRange: range, in: word, language: language) ?? [])
            .filter { !$0.contains("-") }
        let costs = guesses.map { guess in
            let slip = Self.measureSlip(from: typedWord, to: guess.lowercased())

            // A name is only likely if just its capital is missing.
            let isName = guess != guess.lowercased() && slip > 0
            return slip - (Self.commonWords.contains(guess) ? 0.25 : 0) + (isName ? 0.5 : 0)
        }

        // The checker's own order decides between guesses with the same cost.
        return guesses.indices
            .sorted { (costs[$0], $0) < (costs[$1], $1) }
            .map { Self.copyCapital(of: word, to: guesses[$0]) }
    }

    /// Whether to replace the word with the correction without asking.
    func isSure(_ correction: String, for word: String) -> Bool {
        if lexicon[word.lowercased()] == correction {
            return true
        }

        let mostSlip = switch word.count {
        case ...3: 0.5
        case ...7: 1.0
        default: 2.0
        }
        return Self.measureSlip(from: word.lowercased(), to: correction.lowercased()) <= mostSlip
    }

    /// Stops correcting the word while this keyboard is open.
    func ignore(_ word: String) {
        checker.ignoreWord(word)
    }

    /// Stops correcting the word, in every app.
    func learn(_ word: String) {
        UITextChecker.learnWord(word)
    }

    /// Counts the mistakes that turn one word into the other. The slips that fingers make
    /// are cheaper: a key next to the right one, two letters swapped, and a letter that is
    /// doubled or not. The first letter is rarely wrong in another way.
    static func measureSlip(from word: String, to other: String) -> Double {
        let from = Array(word)
        let to = other.filter { $0 != "'" && $0 != "’" }.map { $0 }
        var costs = [[Double]](repeating: [Double](repeating: 0, count: to.count + 1), count: from.count + 1)

        for row in 0...from.count {
            for column in 0...to.count {
                var cost = Double.infinity

                if row == 0 && column == 0 {
                    cost = 0
                }

                if row > 0 {
                    let isDoubled = row > 1 && from[row - 1] == from[row - 2]
                    cost = min(cost, costs[row - 1][column] + (isDoubled ? 0.5 : 1))
                }

                if column > 0 {
                    let isDoubled = column > 1 && to[column - 1] == to[column - 2]
                    cost = min(cost, costs[row][column - 1] + (isDoubled ? 0.5 : 1))
                }

                if row > 0 && column > 0 {
                    let (letter, otherLetter) = (from[row - 1], to[column - 1])
                    var change = 0.0

                    if letter != otherLetter {
                        change = areNeighbors(letter, otherLetter) ? 0.5 : row == 1 && column == 1 ? 2 : 1
                    }

                    cost = min(cost, costs[row - 1][column - 1] + change)

                    if row > 1 && column > 1 && letter == to[column - 2] && from[row - 2] == otherLetter {
                        cost = min(cost, costs[row - 2][column - 2] + 0.5)
                    }
                }

                costs[row][column] = cost
            }
        }

        return costs[from.count][to.count]
    }

    private static func areNeighbors(_ letter: Character, _ other: Character) -> Bool {
        guard let place = findPlace(of: letter), let otherPlace = findPlace(of: other) else {
            return false
        }

        return hypot(place.x - otherPlace.x, place.y - otherPlace.y) < 1.2
    }

    private static func findPlace(of letter: Character) -> CGPoint? {
        for (row, letters) in KeyLayout.letters.enumerated() {
            if let index = letters.firstIndex(of: letter) {
                let column = letters.distance(from: letters.startIndex, to: index)
                return CGPoint(x: Double(column) + Double(10 - letters.count) / 2, y: Double(row))
            }
        }

        return nil
    }

    private static func copyCapital(of word: String, to correction: String) -> String {
        guard word.first?.isUppercase == true, correction == correction.lowercased() else {
            return correction
        }

        return correction.prefix(1).uppercased() + correction.dropFirst()
    }

    private static func findLanguage() -> String {
        let preferred = Locale.preferredLanguages.map { $0.replacing("-", with: "_") }
        return preferred.first { $0.hasPrefix("en_") && UITextChecker.availableLanguages.contains($0) } ?? "en_US"
    }
}
