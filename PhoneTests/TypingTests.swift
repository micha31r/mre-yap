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

        #expect(document.text == "I don't know, teh")
        #expect(typing.suggestions.prefix(2) == ["teh", "the"])

        type(" ")

        #expect(document.text == "I don't know, the ")
        #expect(typing.suggestions.isEmpty)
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
        typing.choose("like")
        #expect(document.text == "So like ")

        type(", ")
        #expect(document.text == "So like, ")
    }

    @Test func aSpaceFollowsASuggestionOnce() {
        type("so liek")
        typing.choose("like")
        type(" \"")
        #expect(document.text == "So like \"")

        type("liek")
        typing.choose("like")
        type("  ")
        #expect(document.text == "So like \"like. ")
    }

    @Test func aSelectionIsReplacedWithTheWord() {
        type("i dont")
        document.selectedText = "know"
        type(" ")

        #expect(document.text == "I don't ")
    }

    @Test func quotationMarksStay() {
        type("say 'dont' ok ")

        #expect(document.text == "Say 'dont' ok ")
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

        #expect(typing.keySet == .numbers)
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

    private func type(_ text: String) {
        for character in text {
            typing.press(character == " " ? .space : .character(String(character)))
        }
    }
}


struct SpellerTests {
    private let speller = Speller()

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
    }
}


struct KeyLayoutTests {
    private let size = CGSize(width: 400, height: 216)

    @Test(arguments: [KeySet.letters, .numbers, .symbols], [true, false])
    func rowsFillTheKeyboard(keySet: KeySet, hasGlobe: Bool) {
        let cells = KeyLayout.makeCells(for: keySet, extraCharacters: "@.", hasGlobe: hasGlobe, in: size)

        for y in [27.0, 135, 189] {
            let row = cells.filter { $0.frame.minY < y && $0.frame.maxY > y }
            #expect(abs(row.first!.frame.minX - 4) < 0.01)
            #expect(abs(row.last!.frame.maxX - 396) < 0.01)
        }
    }

    @Test func everyPointHasAKey() {
        let cells = KeyLayout.makeCells(for: .letters, extraCharacters: "", hasGlobe: false, in: size)

        func findKey(_ x: Double, _ y: Double) -> Key? {
            KeyLayout.findCell(nearest: CGPoint(x: x, y: y), in: cells)?.key
        }

        #expect(findKey(0, 80) == .character("a"))
        #expect(findKey(399, 0) == .character("p"))
        #expect(findKey(200, 200) == .space)
    }
}


private final class FakeDocument: NSObject, UITextDocumentProxy {
    var text = ""
    var selectedText: String?
    var cursorOffset = 0

    // Some apps do not say what is written in the box.
    var isSilent = false

    var autocapitalizationType = UITextAutocapitalizationType.sentences
    var autocorrectionType = UITextAutocorrectionType.default
    var keyboardType = UIKeyboardType.default
    var returnKeyType = UIReturnKeyType.default

    var documentContextBeforeInput: String? { isSilent ? nil : text }
    var documentContextAfterInput: String? { nil }
    var documentInputMode: UITextInputMode? { nil }
    let documentIdentifier = UUID()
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
