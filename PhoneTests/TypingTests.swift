import Testing
import UIKit


struct TypingTests {
    private let document = FakeDocument()
    private let typing = Typing()

    init() {
        typing.document = document
        typing.readDocument()
    }

    @Test func sentencesStartWithACapital() {
        #expect(typing.shift == .on)

        type("yes. no")

        #expect(document.text == "Yes. No")
        #expect(typing.shift == .off)
    }

    @Test func twoShiftsLockCapitals() {
        typing.press(.shift)
        typing.press(.shift)
        type("ab c")

        #expect(document.text == "AB C")
        #expect(typing.shift == .locked)

        typing.press(.shift)
        type("d")

        #expect(document.text == "AB Cd")
    }

    @Test func aBoxCanTurnOffCapitalsAndCorrections() {
        document.autocapitalizationType = UITextAutocapitalizationType.none
        document.autocorrectionType = .no
        document.text = "a"
        typing.readDocument()
        typing.press(.delete)
        type("teh ")

        #expect(document.text == "teh ")
    }

    @Test func twoSpacesEndASentence() {
        type("ok  so")

        #expect(document.text == "Ok. So")
    }

    @Test func aMistakeIsCorrectedWhenTheWordEnds() {
        type("i dont knwo, teh")

        #expect(document.text == "I don’t know, teh")
        #expect(typing.suggestions.prefix(2) == [
            .init(text: "teh", kind: .typedWord), .init(text: "the", kind: .correction),
        ])

        type(" ")

        #expect(document.text == "I don’t know, the ")
        #expect(typing.suggestions.isEmpty)
    }

    @Test func wordsAreCompletedAndPredicted() {
        typing.vocabulary = Vocabulary(text: "I\tdon't\nthank\tyou\nthat's\nthanks\n^\tI thank\nI thank\tyou him")
        #expect(suggestedTexts == ["I", "Thank"])

        type("th")
        #expect(suggestedTexts == ["Th", "Thank", "That’s"])

        typing.choose(typing.suggestions[1])
        #expect(document.text == "Thank ")
        #expect(suggestedTexts == ["you"])

        document.text = ""
        type("i ")
        #expect(suggestedTexts == ["don’t"])

        document.autocorrectionType = .no
        type("t")
        #expect(suggestedTexts.isEmpty)
    }

    @Test func suggestionsHaveTheCapitalsOfTheShiftKey() {
        typing.vocabulary = Vocabulary(text: "for\nthe\nyou\tfor")
        type("you ")
        #expect(suggestedTexts == ["for"])

        typing.press(.shift)
        #expect(suggestedTexts == ["For"])

        typing.press(.shift)
        #expect(suggestedTexts == ["FOR"])

        type("t")
        #expect(suggestedTexts.contains("THE"))
    }

    @Test func aHeldShiftKeyTypesCapitals() {
        type("a ")
        typing.press(.shift)
        typing.holdShift()
        type("nas")
        typing.releaseShift(isTyping: false)
        type("a")
        #expect(document.text == "A NASa")
    }

    @Test func aLetterKeepsItsCapitalWhenShiftIsReleasedFirst() {
        type("a ")
        typing.press(.shift)
        typing.holdShift()
        typing.releaseShift(isTyping: true)
        type("bc")
        #expect(document.text == "A Bc")
    }

    @Test func aSuggestionInASentenceAddsNoSpace() {
        type("i liek")
        document.textAfterCursor = " this"
        chooseCorrection()
        #expect(document.text == "I like")

        type(" ")
        #expect(document.text == "I like ")
    }

    @Test func plainBoxesAreCorrectedWithoutCurlyQuotes() {
        document.keyboardType = .asciiCapable
        typing.readDocument()
        type("dont ")
        #expect(document.text == "Don't ")

        document.keyboardType = .emailAddress
        typing.readDocument()
        #expect(suggestedTexts.isEmpty)
    }

    @Test func aStraightQuotationMarkCanBeChosen() {
        typing.typeExactly("\"")
        type("a\"")
        #expect(document.text == "\"A”")
    }

    @Test func anotherBoxStartsWithLetters() {
        typing.press(.keys(.numbers))
        type("42")
        #expect(typing.keySet == .numbers)

        document.documentIdentifier = UUID()
        typing.readDocument()
        #expect(typing.keySet == .letters)
    }

    @Test func quotationMarksAndDashesAreCurlyAndLong() {
        type("\"it's\" ('so') a--b")
        #expect(document.text == "“It’s” (‘so’) a—b")

        document.text = ""
        document.smartQuotesType = .no
        document.smartDashesType = .no
        type("\"it's\" a--b")
        #expect(document.text == "\"It's\" a--b")
    }

    @Test func theReturnKeyShowsWhatItDoes() {
        #expect(typing.returnKey == .init())

        document.returnKeyType = .search
        document.enablesReturnKeyAutomatically = true
        typing.readDocument()
        #expect(typing.returnKey == .init(icon: "magnifyingglass", name: "search", isBlue: true, isEnabled: false))

        typing.press(.enter)
        #expect(document.text == "")

        type("a")
        #expect(typing.returnKey.isEnabled)
    }

    @Test func deleteTakesACorrectionBack() {
        type("so abd ")
        #expect(document.text == "So and ")

        typing.press(.delete)
        #expect(document.text == "So abd")

        type(" x")
        typing.press(.delete)
        #expect(document.text == "So abd ")
        #expect(!UITextChecker.hasLearnedWord("abd"))
    }

    @Test func namesAndPartsOfAddressesStay() {
        type("ask ")
        typing.press(.shift)
        type("teh or me@teh.xyz ")

        #expect(document.text == "Ask Teh or me@teh.xyz ")
    }

    @Test func aSuggestionReplacesTheWord() {
        type("so liek")
        chooseCorrection()
        #expect(document.text == "So like ")

        type(", ")
        #expect(document.text == "So like, ")
    }

    @Test func aSpaceFollowsASuggestionOnce() {
        type("so liek")
        chooseCorrection()
        type(" \"")
        #expect(document.text == "So like “")

        type("liek")
        chooseCorrection()
        type("  ")
        #expect(document.text == "So like “like. ")
    }

    @Test func aSelectionIsReplacedWithTheWord() {
        type("i dont")
        document.selectedText = "know"
        type(" ")

        #expect(document.text == "I don’t ")
    }

    @Test func quotationMarksStay() {
        type("say 'dont' ok ")

        #expect(document.text == "Say ‘dont’ ok ")
    }

    @Test func eachBoxDecidesOnCapitals() {
        #expect(typing.shift == .on)

        document.autocapitalizationType = UITextAutocapitalizationType.none
        typing.readDocument()

        #expect(typing.shift == .off)
    }

    @Test func aSilentBoxGetsOneCapital() {
        document.isSilent = true
        type("ab")

        #expect(document.text == "Ab")
    }

    @Test func numbersReturnToLettersAfterASpace() {
        typing.press(.keys(.numbers))
        type("42")
        #expect(typing.keySet == .numbers)

        type(" ")
        #expect(typing.keySet == .letters)
    }

    @Test func aNumberBoxOpensWithNumbers() {
        document.keyboardType = .decimalPad
        typing.readDocument()

        #expect(typing.keySet == .decimalPad)
    }

    @Test func theCursorPassesWholeEmoji() {
        document.text = "ok 👍🏽"
        typing.moveCursor(by: -1)

        #expect(document.cursorOffset == -4)
    }

    @Test func wholeWordsAreDeleted() {
        document.text = "one two  "
        typing.deleteWord()

        #expect(document.text == "one ")
    }

    private var suggestedTexts: [String] {
        typing.suggestions.map(\.text)
    }

    @Test func swipedWordsGetTheirSpacesAndCapitals() {
        typing.vocabulary = Vocabulary(text: "hello\nthere\nworld\nthree\ndon't")
        swipe("hello")
        swipe("there")

        #expect(document.text == "Hello there")
        #expect(typing.suggestions.map(\.text) == ["three"])

        typing.choose(typing.suggestions[0])
        swipe("world")
        type(".")
        swipe("don't")
        type("a")

        #expect(document.text == "Hello three world. Don’t a")
    }

    @Test func deleteTakesASwipedWordBack() {
        typing.vocabulary = Vocabulary(text: "hello\nthere")
        swipe("hello")
        swipe("there")
        typing.press(.delete)

        #expect(document.text == "Hello ")

        swipe("there")
        type(" ")
        typing.press(.delete)

        #expect(document.text == "Hello there")
    }

    @Test func namesCanBeSwiped() {
        typing.vocabulary = Vocabulary(text: "hello")
        typing.speller.lexicon = ["priya": "Priya", "omw": "On my way"]
        swipe("hello")
        swipe("priya")

        #expect(document.text == "Hello Priya")
    }

    @Test func aSwipeCorrectsTheTappedWordBeforeIt() {
        typing.vocabulary = Vocabulary(text: "I\nthe\nthink\nhouse")
        type("so i")
        swipe("think")
        type(" teh")
        swipe("house")

        #expect(document.text == "So I think the house")
    }

    @Test func otherSwipedWordsReplaceTheFirstAfterAHashtag() {
        typing.vocabulary = Vocabulary(text: "there\nthree")
        type("#")
        swipe("there")
        typing.choose(typing.suggestions[0])

        #expect(document.text == "#three ")
    }

    @Test func swipesWorkInBoxesThatDoNotSayWhatIsInThem() {
        typing.vocabulary = Vocabulary(text: "hello\nthere")
        document.isSilent = true
        swipe("hello")
        swipe("there")
        type("ab")
        typing.press(.delete)

        #expect(document.text == "Hello there a")
    }

    @Test func aSwipeThatFitsNoWordTypesNothing() {
        typing.vocabulary = Vocabulary(text: "hello")
        swipe("hello")
        swipe("pq")

        #expect(document.text == "Hello")
    }

    private func swipe(_ word: String) {
        typing.swipe(makeSwipe(over: word))
    }

    private func chooseCorrection() {
        typing.choose(typing.suggestions.first { $0.kind == .correction }!)
    }

    private func type(_ text: String) {
        for character in text {
            typing.press(character == " " ? .space : .character(String(character)))
        }
    }
}


struct SpellerTests {
    private let speller: Speller

    init() {
        var speller = Speller()
        speller.vocabulary = Vocabulary(bundle: .keyboard)
        self.speller = speller
    }

    @Test(arguments: [
        "teh": "the", "liek": "like", "wirld": "world", "becuase": "because", "tomorow": "tomorrow", "im": "I'm",
        "Cant": "Can't", "youre": "you're", "Iphone": "iPhone",
    ])
    func slipsAreFound(word: String, meantWord: String) {
        #expect(speller.correct(word).first == meantWord)
        #expect(speller.isSure(meantWord, for: word))
    }

    @Test func rightWordsStay() {
        for word in ["I", "hello", "it's", "Yap"] {
            #expect(speller.correct(word).isEmpty)
        }
    }

    @Test func contactsAndReplacementsAreKnown() {
        var speller = speller
        speller.lexicon = ["omw": "On my way!", "xiaolan": "Xiaolan"]

        #expect(speller.correct("omw") == ["On my way!"])
        #expect(speller.isSure("On my way!", for: "omw"))
        #expect(speller.correct("Xiaolan").isEmpty)
        #expect(speller.correct("Xiaolan's").isEmpty)
        #expect(speller.correct("xiaolan's") == ["Xiaolan's"])
    }
}


struct KeyLayoutTests {
    private let size = CGSize(width: 400, height: 216)

    @Test(arguments: [KeyField.text, .email, .url, .social, .webSearch, .emojiSearch], [true, false])
    func rowsFillTheKeyboard(field: KeyField, hasGlobe: Bool) {
        let cells = KeyLayout.makeCells(for: .letters, field: field, hasGlobe: hasGlobe, in: size)

        for y in [27.0, 135, 189] {
            let row = cells.filter { $0.frame.minY < y && $0.frame.maxY > y }
            #expect(abs(row.first!.frame.minX - 4) < 0.01)
            #expect(abs(row.last!.frame.maxX - 396) < 0.01)
        }
    }

    @Test func everyPointHasAKey() {
        let cells = KeyLayout.makeCells(for: .letters, field: .text, hasGlobe: false, in: size)

        func findKey(_ x: Double, _ y: Double) -> Key? {
            KeyLayout.findCell(nearest: CGPoint(x: x, y: y), in: cells)?.key
        }

        #expect(findKey(0, 80) == .character("a"))
        #expect(findKey(399, 0) == .character("p"))
        #expect(findKey(200, 200) == .space)
    }
}


struct EmojiPickerTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString)!

    @Test func emojiAreFoundByTheirWords() {
        let picker = EmojiPicker(bundle: .keyboard, defaults: defaults)
        picker.open()
        #expect(picker.groups.count == 8)

        picker.startSearch()
        for character in "thumbs u" {
            picker.press(character == " " ? .space : .character(String(character)))
        }
        #expect(picker.results.map(\.text) == ["👍"])

        picker.press(.delete)
        #expect(picker.results.map(\.text) == ["👍", "👎"])
        #expect(!picker.hasNoResults)

        picker.press(.character("q"))
        #expect(picker.hasNoResults)

        picker.press(.enter)
        #expect(picker.query == nil)

        picker.startSearch()
        picker.press(.space)
        #expect(!picker.hasNoResults)
    }

    @Test func skinTonesAndRecentEmojiAreKept() throws {
        let picker = EmojiPicker(bundle: .keyboard, defaults: defaults)
        picker.open()
        let emoji = picker.groups.flatMap(\.emoji)
        let thumb = try #require(emoji.first { $0.text == "👍" })
        let coder = try #require(emoji.first { $0.text == "🧑‍💻" })
        let hand = try #require(emoji.first { $0.text == "✌️" })
        #expect(thumb.skinTones == ["👍🏻", "👍🏼", "👍🏽", "👍🏾", "👍🏿"])
        #expect(coder.skinTones[2] == "🧑🏽‍💻")
        #expect(hand.skinTones[0] == "✌🏻")

        picker.remember("👍🏽", of: thumb)
        picker.remember("✌️", of: hand)

        let nextPicker = EmojiPicker(bundle: .keyboard, defaults: defaults)
        nextPicker.open()
        #expect(nextPicker.groups[0].emoji.map(\.text) == ["✌️", "👍"])
        #expect(nextPicker.applyTone(to: thumb) == "👍🏽")
        #expect(nextPicker.applyTone(to: hand) == "✌️")
    }
}


private extension Bundle {
    static let keyboard = Bundle(url: main.builtInPlugInsURL!.appending(path: "YapKeyboard.appex"))!
}


private final class FakeDocument: NSObject, UITextDocumentProxy {
    var text = ""
    var textAfterCursor: String?
    var selectedText: String?
    var cursorOffset = 0

    // Some apps do not say what is written in the box.
    var isSilent = false

    var autocapitalizationType = UITextAutocapitalizationType.sentences
    var autocorrectionType = UITextAutocorrectionType.default
    var keyboardType = UIKeyboardType.default
    var returnKeyType = UIReturnKeyType.default
    var enablesReturnKeyAutomatically = false
    var smartQuotesType = UITextSmartQuotesType.default
    var smartDashesType = UITextSmartDashesType.default

    var documentContextBeforeInput: String? { isSilent ? nil : text }
    var documentContextAfterInput: String? { textAfterCursor }
    var documentInputMode: UITextInputMode? { nil }
    var documentIdentifier = UUID()
    var hasText: Bool { !text.isEmpty }

    func insertText(_ text: String) {
        self.text += text
        selectedText = nil
    }

    func deleteBackward() {
        if selectedText == nil {
            _ = text.popLast()
        }

        selectedText = nil
    }

    func adjustTextPosition(byCharacterOffset offset: Int) {
        cursorOffset += offset
    }

    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}

    func unmarkText() {}
}


struct SwipeDecoderTests {
    // Each finger misses the keys in its own way.
    @Test(arguments: ["the", "and", "hello", "tomorrow", "keyboard", "don't", "going", "meeting", "work"], [-0.2, 0.2])
    func wordsAreFoundInAllOthers(word: String, miss: Double) {
        let vocabulary = Vocabulary(bundle: .keyboard)
        let path = makeSwipe(over: word).map { CGPoint(x: $0.x + miss, y: $0.y - miss / 2) }

        #expect(vocabulary.swipes.decode(path).prefix(3).contains { $0.text == word })
    }

    @Test func thePointsOnTheKeysFitTheDecoder() {
        let size = CGSize(width: 402, height: 216)

        for cell in KeyLayout.makeCells(for: .letters, field: .text, hasGlobe: false, in: size) {
            if case .character(let letter) = cell.key {
                let point = KeyLayout.measureInKeys(CGPoint(x: cell.frame.midX, y: cell.frame.midY), in: size)
                let place = makeSwipe(over: letter)[0]
                #expect(abs(point.x - place.x) < 0.001 && abs(point.y - place.y) < 0.001)
            }
        }
    }
}


/// Returns a straight line from key to key.
private func makeSwipe(over word: String) -> [CGPoint] {
    word.filter(\.isLetter).compactMap { letter in
        for (row, letters) in KeyLayout.letters.enumerated() {
            if let index = letters.firstIndex(of: letter) {
                let column = letters.distance(from: letters.startIndex, to: index)
                return CGPoint(x: Double(column) + Double(10 - letters.count) / 2 + 0.5, y: Double(row))
            }
        }

        return nil
    }
}
