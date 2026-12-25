nonisolated enum TextSpacing {
    /// Adds the spaces that separate the text from the words on either side of it.
    static func addSpaces(to text: String, before: String, after: String) -> String {
        guard let first = text.first, let last = text.last else {
            return text
        }

        var spacedText = text

        if let previous = before.last, endsWord(previous), startsWord(first) {
            spacedText = " " + spacedText
        }

        if let next = after.first, startsWord(next), endsWord(last) {
            spacedText += " "
        }

        return spacedText
    }

    private static func endsWord(_ character: Character) -> Bool {
        let endings: Set<Character> = [".", ",", "!", "?", ":", ";", ")", "]", "}", "%", "”", "…"]
        return isSpacedLetter(character) || endings.contains(character)
    }

    private static func startsWord(_ character: Character) -> Bool {
        let beginnings: Set<Character> = ["(", "[", "{", "“", "$"]
        return isSpacedLetter(character) || beginnings.contains(character)
    }

    private static func isSpacedLetter(_ character: Character) -> Bool {
        character.isNumber || (character.isLetter && !isWrittenWithoutSpaces(character))
    }

    // Chinese, Japanese and Thai have no spaces between words.
    private static func isWrittenWithoutSpaces(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else {
            return false
        }

        switch scalar.value {
        case 0x0E00...0x0E7F, 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0x20000...0x323AF:
            return true
        default:
            return false
        }
    }
}
