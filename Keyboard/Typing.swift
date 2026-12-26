import Observation
import UIKit


/// Types into the text box of another app, with the help that iOS only gives to its own
/// keyboard: capital letters, corrections, and a full stop for two spaces.
@Observable
final class Typing {
    enum Shift {
        case off
        case on
        case locked
    }

    private struct Correction {
        let typedWord: String

        // With the character that ended the word.
        let insertedText: String
    }

    private(set) var keySet = KeySet.letters
    private(set) var shift = Shift.off
    private(set) var enterTitle: String?
    private(set) var extraCharacters = ""

    // The misspelled word before the cursor, and then its corrections.
    private(set) var suggestions: [String] = []

    @ObservationIgnored weak var document: (any UITextDocumentProxy)?
    @ObservationIgnored var speller = Speller()

    @ObservationIgnored private var keyboardType: UIKeyboardType?
    @ObservationIgnored private var capitalization: UITextAutocapitalizationType?
    @ObservationIgnored private var seenText: String?
    @ObservationIgnored private var lastShift: ContinuousClock.Instant?
    @ObservationIgnored private var lastSpace: ContinuousClock.Instant?

    // What the next key can take back.
    @ObservationIgnored private var correction: Correction?
    @ObservationIgnored private var hasAddedSpace = false

    private static let wordEndings = ".,?!:;)\""

    private static let enterTitles: [UIReturnKeyType: String] = [
        .go: "go", .google: "search", .yahoo: "search", .search: "search", .send: "send", .next: "next",
        .done: "done", .join: "join", .route: "route", .continue: "continue", .emergencyCall: "call",
    ]

    private var textBeforeCursor: String {
        document?.documentContextBeforeInput ?? ""
    }

    func press(_ key: Key) {
        let previousSpace = lastSpace
        lastSpace = nil

        switch key {
        case .character(let character):
            type(character)
        case .space:
            typeSpace(after: previousSpace)
        case .enter:
            if let correction = findCorrection(before: "") {
                replaceWord(with: correction.insertedText)
            }

            insert("\n")
            keySet = .letters
        case .delete:
            delete()
        case .shift:
            pressShift()
        case .keys(let keySet):
            self.keySet = keySet
        case .nextKeyboard:
            break
        }
    }

    /// Uses a suggestion. The first one is the word itself, which is then learned.
    func choose(_ suggestion: String) {
        if suggestion == suggestions.first {
            speller.learn(suggestion)
        } else {
            replaceWord(with: suggestion)
        }

        insert(" ")
        hasAddedSpace = true
    }

    func deleteWord() {
        let text = textBeforeCursor
        let spaceCount = text.reversed().prefix(while: \.isWhitespace).count
        let wordLength = text.dropLast(spaceCount).reversed().prefix { !$0.isWhitespace }.count
        deleteBackward(count: max(spaceCount + wordLength, 1))
        readDocument()
    }

    func moveCursor(by characterCount: Int) {
        let passedText = characterCount < 0
            ? textBeforeCursor.suffix(-characterCount)
            : (document?.documentContextAfterInput ?? "").prefix(characterCount)

        // iOS counts an emoji as several characters, and would stop inside it.
        let extraCount = passedText.utf16.count - passedText.count
        document?.adjustTextPosition(
            byCharacterOffset: characterCount < 0 ? characterCount - extraCount : characterCount + extraCount
        )
    }

    /// Looks at the text box again, after a key or a change that came from the app.
    func readDocument() {
        if document?.keyboardType != keyboardType {
            readKeyboardType()
        }

        enterTitle = document?.returnKeyType.flatMap { Self.enterTitles[$0] }

        // iOS also reports the changes of the keys, and shift may have been pressed since.
        guard textBeforeCursor != seenText || document?.autocapitalizationType != capitalization else {
            return
        }

        seenText = textBeforeCursor
        capitalization = document?.autocapitalizationType
        correction = nil
        hasAddedSpace = false

        if shift != .locked {
            shift = needsCapital(after: textBeforeCursor) ? .on : .off
        }

        let word = findWord()
        let corrections = word.map(speller.correct) ?? []
        suggestions = corrections.isEmpty ? [] : [word!] + corrections.prefix(2)
    }

    private func readKeyboardType() {
        keyboardType = document?.keyboardType

        switch keyboardType {
        case .numberPad, .decimalPad, .asciiCapableNumberPad, .numbersAndPunctuation:
            keySet = .numbers
        default:
            keySet = .letters
        }

        extraCharacters = switch keyboardType {
        case .emailAddress: "@."
        case .URL: "/."
        case .webSearch: "."
        default: ""
        }
    }

    private func type(_ character: String) {
        let text = shift == .off ? character : character.uppercased()
        var correction: Correction?

        if shift == .on {
            shift = .off
        }

        if Self.wordEndings.contains(character) {
            // A quotation mark can also start the next word.
            if hasAddedSpace, character != "\"" {
                deleteBackward(count: 1)
            }

            correction = findCorrection(before: text)
        }

        if let correction {
            replaceWord(with: correction.insertedText)
            readDocument()
        } else {
            insert(text)
        }

        self.correction = correction

        // An apostrophe is in the middle of a word.
        if character == "'" {
            keySet = .letters
        }
    }

    private func typeSpace(after previousSpace: ContinuousClock.Instant?) {
        keySet = .letters

        if hasAddedSpace {
            hasAddedSpace = false
            lastSpace = .now
            return
        }

        let isDouble = previousSpace.map { $0.duration(to: .now) < .seconds(0.8) } ?? false

        if isDouble, textBeforeCursor.last == " ", textBeforeCursor.dropLast().last?.isEndOfWord == true {
            deleteBackward(count: 1)
            insert(". ")
            return
        }

        let correction = findCorrection(before: " ")

        if let correction {
            replaceWord(with: correction.insertedText)
            readDocument()
        } else {
            insert(" ")
        }

        self.correction = correction
        lastSpace = .now
    }

    private func delete() {
        if let correction {
            deleteBackward(count: correction.insertedText.count)
            speller.ignore(correction.typedWord)
            insert(correction.typedWord)
        } else {
            deleteBackward(count: 1)
            readDocument()
        }
    }

    private func pressShift() {
        if let lastShift, lastShift.duration(to: .now) < .seconds(0.3) {
            shift = .locked
            self.lastShift = nil
        } else {
            shift = shift == .off ? .on : .off
            lastShift = .now
        }
    }

    private func insert(_ text: String) {
        document?.insertText(text)
        readDocument()
    }

    private func deleteBackward(count: Int) {
        for _ in 0..<count {
            document?.deleteBackward()
        }
    }

    private func replaceWord(with text: String) {
        if document?.selectedText?.isEmpty == false {
            deleteBackward(count: 1)
        }

        deleteBackward(count: suggestions.first?.count ?? 0)
        document?.insertText(text)
    }

    private func findCorrection(before ending: String) -> Correction? {
        guard suggestions.count > 1, let word = findWord(), word == suggestions[0],
              document?.autocorrectionType != .no,
              speller.isSure(suggestions[1], for: word) else {
            return nil
        }

        // Capitals that iOS would not have added are part of a name.
        let isName = word.dropFirst().contains(where: \.isUppercase)
            || word.first!.isUppercase && !needsCapital(after: String(textBeforeCursor.dropLast(word.count)))
        return isName ? nil : Correction(typedWord: word, insertedText: suggestions[1] + ending)
    }

    /// Returns the word that ends at the cursor, but no part of a web or email address.
    private func findWord() -> String? {
        guard keyboardType != .emailAddress, keyboardType != .URL,
              document?.documentContextAfterInput?.first?.isLetter != true else {
            return nil
        }

        let text = textBeforeCursor
        let word = String(text.reversed().prefix { $0.isLetter || $0.isApostrophe }.reversed())

        guard let first = word.first, let last = word.last, !first.isApostrophe, !last.isApostrophe else {
            return nil
        }

        if let previous = text.dropLast(word.count).last, !previous.isWhitespace, !"([\"“-—".contains(previous) {
            return nil
        }

        return word
    }

    private func needsCapital(after text: String) -> Bool {
        switch document?.autocapitalizationType ?? .sentences {
        case .none:
            return false
        case .allCharacters:
            return true
        case .words:
            return text.last?.isWhitespace ?? true
        default:
            let spaces = text.reversed().prefix(while: \.isWhitespace)
            let previous = text.dropLast(spaces.count).last { !")\"”’'".contains($0) }
            return previous == nil || spaces.contains(where: \.isNewline)
                || !spaces.isEmpty && ".!?".contains(previous!)
        }
    }
}


private extension Character {
    var isApostrophe: Bool {
        self == "'" || self == "’"
    }

    var isEndOfWord: Bool {
        isLetter || isNumber || ")\"”’'%".contains(self)
    }
}
