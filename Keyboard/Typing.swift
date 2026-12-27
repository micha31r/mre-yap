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

    struct ReturnKey: Equatable {
        var icon = "return"
        var name = "return"
        var isBlue = false
        var isEnabled = true
    }

    struct Suggestion: Hashable {
        enum Kind {
            case typedWord

            // Replaces the word when it ends.
            case correction
            case other
        }

        let text: String
        let kind: Kind
    }

    // What the shift key and the suggestions depend on.
    private struct Box: Equatable {
        let id: UUID?
        let text: String
        let keyboardType: UIKeyboardType?
        let capitalization: UITextAutocapitalizationType?
        let autocorrection: UITextAutocorrectionType?
    }

    private struct Correction {
        let typedWord: String

        // With the character that ended the word.
        let insertedText: String
    }

    private(set) var keySet = KeySet.letters
    private(set) var field = KeyField.text
    private(set) var shift = Shift.off
    private(set) var returnKey = ReturnKey()
    private(set) var suggestions: [Suggestion] = []

    @ObservationIgnored weak var document: (any UITextDocumentProxy)?
    @ObservationIgnored var speller = Speller()

    var vocabulary: Vocabulary {
        get { speller.vocabulary }
        set {
            speller.vocabulary = newValue
            suggestions = makeSuggestions()
        }
    }

    @ObservationIgnored private var seenBox: Box?
    @ObservationIgnored private var isShiftHeld = false
    @ObservationIgnored private var lastShift: ContinuousClock.Instant?
    @ObservationIgnored private var lastSpace: ContinuousClock.Instant?

    // What the next key can take back.
    @ObservationIgnored private var correction: Correction?
    @ObservationIgnored private var hasAddedSpace = false
    @ObservationIgnored private var swipedWord: String?

    private static let wordEndings = ".,?!:;)\""

    private static let returnKeys: [UIReturnKeyType: ReturnKey] = [
        .go: ReturnKey(icon: "arrow.right", name: "go", isBlue: true),
        .join: ReturnKey(icon: "arrow.right", name: "join", isBlue: true),
        .route: ReturnKey(icon: "arrow.right", name: "route", isBlue: true),
        .search: ReturnKey(icon: "magnifyingglass", name: "search", isBlue: true),
        .google: ReturnKey(icon: "magnifyingglass", name: "search", isBlue: true),
        .yahoo: ReturnKey(icon: "magnifyingglass", name: "search", isBlue: true),
        .send: ReturnKey(icon: "arrow.up", name: "send", isBlue: true),
        .done: ReturnKey(icon: "checkmark", name: "done", isBlue: true),
        .emergencyCall: ReturnKey(icon: "phone", name: "emergency call", isBlue: true),
        .next: ReturnKey(icon: "chevron.right", name: "next"),
        .continue: ReturnKey(icon: "chevron.right", name: "continue"),
    ]

    private var textBeforeCursor: String {
        document?.documentContextBeforeInput ?? ""
    }

    // Not for addresses and numbers.
    private var isForWords: Bool {
        switch document?.keyboardType {
        case nil, .default, .asciiCapable, .twitter, .webSearch: true
        default: false
        }
    }

    var canSwipe: Bool {
        keySet == .letters && isForWords
    }

    var isInsideWord: Bool {
        swipedWord == nil && textBeforeCursor.last?.isLetter == true
    }

    private var hasCurlyQuotes: Bool {
        isForWords && document?.keyboardType != .asciiCapable && document?.smartQuotesType != .no
    }

    private var hasLongDashes: Bool {
        isForWords && document?.keyboardType != .asciiCapable && document?.smartDashesType != .no
    }

    func press(_ key: Key) {
        let previousSpace = lastSpace
        lastSpace = nil

        switch key {
        case .character(let character):
            type(character)
        case .space:
            typeSpace(after: previousSpace)
        case .enter where returnKey.isEnabled:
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
        case .enter, .nextKeyboard:
            break
        }
    }

    /// Uses a suggestion. A misspelled word that is chosen as it is gets learned.
    func choose(_ suggestion: Suggestion) {
        if suggestion.kind != .typedWord {
            replaceWord(with: suggestion.text)
        } else if !speller.correct(straighten(suggestion.text)).isEmpty {
            speller.learn(straighten(suggestion.text))
        }

        // In the middle of a sentence, the space is already there.
        if let next = document?.documentContextAfterInput?.first, !next.isNewline, !next.isLetter, !next.isNumber {
            readDocument()
        } else {
            insert(" ")
            hasAddedSpace = true
        }
    }

    /// Types the word that a finger drew over the keys, and suggests the ones that are close.
    func swipe(_ path: [CGPoint]) {
        let last = textBeforeCursor.last
        let isAfterWord = last.map { !$0.isWhitespace && !"([{“‘\"'-—/@#".contains($0) } ?? false
        let needsSpace = swipedWord != nil || isAfterWord && !hasAddedSpace
        let nextWords = vocabulary.predictNextWords(after: straighten(textBeforeCursor) + (needsSpace ? " " : ""))
        let words = speller.readSwipe(path, expected: nextWords)

        guard !words.isEmpty else {
            return
        }

        if needsSpace {
            let isCapital = shift == .on
            typeSpace(after: nil)
            shift = isCapital && shift == .off ? .on : shift
        }

        lastSpace = nil
        var texts: [String] = []

        for text in words.map({ smarten(applyCapital(to: $0)) }) where !texts.contains(text) {
            texts.append(text)
        }

        if shift == .on && !isShiftHeld {
            shift = .off
        }

        insert(texts[0])
        swipedWord = texts[0]
        suggestions = texts.dropFirst().prefix(3).map { Suggestion(text: $0, kind: .other) }
    }

    /// Types what was chosen from the menu of a key, such as a straight quotation mark.
    func typeExactly(_ character: String) {
        lastSpace = nil
        type(character, isExact: true)
    }

    /// Types capitals until the shift key is released.
    func holdShift() {
        isShiftHeld = true

        if shift == .off {
            shift = .on
        }
    }

    /// - Parameter isTyping: Whether another key is down, which still needs its capital.
    func releaseShift(isTyping: Bool) {
        if isShiftHeld, !isTyping, shift == .on {
            shift = needsCapital(after: textBeforeCursor) ? .on : .off
        }

        isShiftHeld = false
    }

    func insertEmoji(_ emoji: String) {
        insert(emoji)
    }

    /// Returns what a key types with the current shift.
    func applyShift(to character: String) -> String {
        let capital = character.uppercased()

        // Not every character has a capital, and ".com" keeps its small letters.
        return shift != .off && character.count == 1 && capital.count == 1 ? capital : character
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
        var returnKey = document?.returnKeyType.flatMap { Self.returnKeys[$0] } ?? ReturnKey()
        returnKey.isEnabled = document?.enablesReturnKeyAutomatically != true || document?.hasText == true

        if returnKey != self.returnKey {
            self.returnKey = returnKey
        }

        let box = Box(
            id: document?.boxID,
            text: textBeforeCursor,
            keyboardType: document?.keyboardType,
            capitalization: document?.autocapitalizationType,
            autocorrection: document?.autocorrectionType
        )

        // iOS also reports the changes of the keys, and shift may have been pressed since.
        guard box != seenBox else {
            return
        }

        if box.id != seenBox?.id || box.keyboardType != seenBox?.keyboardType {
            showKeys(for: box.keyboardType)
        }

        seenBox = box
        correction = nil
        hasAddedSpace = false
        swipedWord = nil

        if shift != .locked && !isShiftHeld {
            shift = needsCapital(after: textBeforeCursor) ? .on : .off
        }

        suggestions = makeSuggestions()
    }

    private func makeSuggestions() -> [Suggestion] {
        // Some boxes do not say what is in them.
        let isUnknown = textBeforeCursor.isEmpty && document?.hasText == true

        guard document?.autocorrectionType != .no, isForWords, !isUnknown else {
            return []
        }

        guard let word = findWord() else {
            return vocabulary.predictNextWords(after: straighten(textBeforeCursor)).map {
                Suggestion(text: smarten(applyCapital(to: $0)), kind: .other)
            }
        }

        let typedWord = straighten(word)
        let isAllCapitals = shift == .locked || word.count > 1 && word == word.uppercased()
        let corrections = speller.correct(typedWord)

        // Some words have another spelling in the person's English.
        let completions = vocabulary.complete(typedWord, count: 3)
            .filter { speller.correct($0).isEmpty }
            .prefix(2)
            .map { Speller.copyCapital(of: word, to: $0) }
        var suggestions = [Suggestion(text: word, kind: .typedWord)]

        if let best = corrections.first, speller.isSure(best, for: typedWord), !isName(word) {
            suggestions.append(Suggestion(text: smarten(best), kind: .correction))
        }

        for text in (completions + corrections).map({ smarten(isAllCapitals ? $0.uppercased() : $0) })
        where suggestions.count < 3 && !suggestions.contains(where: { $0.text == text }) {
            suggestions.append(Suggestion(text: text, kind: .other))
        }

        return suggestions
    }

    // Capitals that iOS would not have added are part of a name.
    private func isName(_ word: String) -> Bool {
        word.dropFirst().contains(where: \.isUppercase)
            || word.first!.isUppercase && !needsCapital(after: String(textBeforeCursor.dropLast(word.count)))
    }

    private func applyCapital(to text: String) -> String {
        switch shift {
        case .off: text
        case .on: text.prefix(1).uppercased() + text.dropFirst()
        case .locked: text.uppercased()
        }
    }

    private func showKeys(for keyboardType: UIKeyboardType?) {
        keySet = switch keyboardType {
        case .numberPad, .asciiCapableNumberPad: .numberPad
        case .decimalPad: .decimalPad
        case .numbersAndPunctuation: .numbers
        default: .letters
        }

        field = switch keyboardType {
        case .emailAddress: .email
        case .URL: .url
        case .twitter: .social
        case .webSearch: .webSearch
        default: .text
        }
    }

    private func type(_ character: String, isExact: Bool = false) {
        var text = applyShift(to: character)
        var correction: Correction?

        if !isExact {
            text = makeSmart(text)
        }

        // The next word, as the finger left the keys after the last one.
        if swipedWord != nil, character.first!.isLetter {
            insert(" ")
        }

        if shift == .on && !isShiftHeld {
            shift = .off
        }

        if Self.wordEndings.contains(character) {
            // A quotation mark can also start the next word.
            if hasAddedSpace, character != "\"" {
                deleteBackward(count: 1)
            }

            correction = findCorrection(before: text)
        } else if character == "-", !isExact, hasLongDashes, textBeforeCursor.last == "-" {
            deleteBackward(count: 1)
            text = "—"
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
            speller.ignore(straighten(correction.typedWord))
            insert(correction.typedWord)
        } else if let swipedWord {
            deleteBackward(count: swipedWord.count)
            readDocument()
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

        suggestions = makeSuggestions()
    }

    private func insert(_ text: String) {
        swipedWord = nil
        document?.insertText(text)
        readDocument()
    }

    private func deleteBackward(count: Int) {
        swipedWord = nil

        for _ in 0..<count {
            document?.deleteBackward()
        }
    }

    private func replaceWord(with text: String) {
        let word = swipedWord ?? findWord()

        if document?.selectedText?.isEmpty == false {
            deleteBackward(count: 1)
        }

        deleteBackward(count: word?.count ?? 0)
        document?.insertText(text)
    }

    private func findCorrection(before ending: String) -> Correction? {
        guard let word = findWord(), word == suggestions.first?.text,
              let correction = suggestions.first(where: { $0.kind == .correction }) else {
            return nil
        }

        return Correction(typedWord: word, insertedText: correction.text + ending)
    }

    /// Returns the word that ends at the cursor, but no part of a web address.
    private func findWord() -> String? {
        guard document?.documentContextAfterInput?.first?.isLetter != true else {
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

    /// Returns the curly quotation mark or apostrophe for a straight one.
    private func makeSmart(_ character: String) -> String {
        guard hasCurlyQuotes, "'\"".contains(character) else {
            return character
        }

        let isOpening = textBeforeCursor.last.map { $0.isWhitespace || "([{-—“‘".contains($0) } ?? true

        if character == "'" {
            return isOpening ? "‘" : "’"
        } else {
            return isOpening ? "“" : "”"
        }
    }

    private func smarten(_ word: String) -> String {
        hasCurlyQuotes ? word.replacing("'", with: "’") : word
    }

    private func straighten(_ text: String) -> String {
        text.replacing("’", with: "'")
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
            let previous = text.dropLast(spaces.count).last { !"()\"“”‘’'".contains($0) }
            return previous == nil || spaces.contains(where: \.isNewline)
                || !spaces.isEmpty && ".!?".contains(previous!)
        }
    }
}


extension UITextDocumentProxy {
    /// Between two boxes there is none, although UIKit declares that there always is.
    var boxID: UUID? {
        perform(#selector(getter: documentIdentifier))?.takeUnretainedValue() as? UUID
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
