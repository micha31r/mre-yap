import CoreGraphics


enum KeySet {
    case letters
    case numbers
    case symbols
    case numberPad
    case decimalPad
    case emoji
}


enum Key: Equatable {
    case character(String)
    case shift
    case delete
    case keys(KeySet)
    case nextKeyboard
    case space
    case enter
}


/// What is written in the text box, which decides on the keys around the space bar.
enum KeyField {
    case text
    case email
    case url
    case social
    case webSearch
    case emojiSearch
}


struct KeyCell: Equatable {
    let key: Key

    // Cells touch each other, so there is nothing to hit between two keys.
    let frame: CGRect
}


/// Places the keys like iOS does on its English keyboard.
enum KeyLayout {
    // Each row is 10 columns wide. A gap has no key.
    private typealias Row = [(key: Key?, columns: Double)]

    nonisolated static let letters = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let numbers = ["1234567890", "-/:;()$&@\"", ".,?!'"]
    private static let symbols = ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"]

    // What holding a key offers, from the most to the least used.
    private static let variants: [String: [String]] = [
        "a": ["à", "á", "â", "ä", "æ", "ã", "å", "ā", "ǎ"], "c": ["ç", "ć", "č"], "d": ["ð", "ď"],
        "e": ["é", "è", "ê", "ë", "ē", "ė", "ę", "ě", "ẽ"], "g": ["ğ", "ġ"], "h": ["ħ"],
        "i": ["í", "ì", "î", "ï", "ī", "į", "ı", "ǐ", "ĩ"], "k": ["ķ"], "l": ["ł", "ļ", "ľ"],
        "n": ["ñ", "ń", "ņ", "ň"], "o": ["ó", "ò", "ô", "ö", "õ", "ø", "œ", "ō", "ǒ"], "r": ["ř"],
        "s": ["ß", "ś", "š", "ş"], "t": ["ț", "ť", "þ"], "u": ["ú", "ù", "û", "ü", "ū", "ů", "ű", "ǔ", "ũ"],
        "w": ["ŵ"], "y": ["ý", "ÿ", "ŷ"], "z": ["ž", "ź", "ż"], "0": ["°"], "-": ["–", "—", "•"],
        "/": ["\\"], "$": ["€", "£", "¥", "₩", "₽", "¢"], "&": ["§"], "\"": ["”", "“", "„", "»", "«"],
        ".": ["…"], "?": ["¿"], "!": ["¡"], "'": ["’", "‘", "`"], "%": ["‰"], "=": ["≠", "≈"],
        ".com": [".net", ".org", ".edu"],
    ]

    private static let sideMargin = 4.0

    static func makeCells(
        for keySet: KeySet,
        field: KeyField,
        hasGlobe: Bool,
        decimalSeparator: String = ".",
        in size: CGSize
    ) -> [KeyCell] {
        let rows = switch keySet {
        case .letters, .emoji:
            makeRows(letters, thirdRowKey: .shift, otherKeys: .numbers, field: field, hasGlobe: hasGlobe)
        case .numbers:
            makeRows(numbers, thirdRowKey: .keys(.symbols), otherKeys: .letters, field: field, hasGlobe: hasGlobe)
        case .symbols:
            makeRows(symbols, thirdRowKey: .keys(.numbers), otherKeys: .letters, field: field, hasGlobe: hasGlobe)
        case .numberPad:
            makePad(lastRowKey: hasGlobe ? .nextKeyboard : nil)
        case .decimalPad:
            makePad(lastRowKey: .character(decimalSeparator))
        }
        let columnWidth = (size.width - 2 * sideMargin) / 10
        let rowHeight = size.height / CGFloat(rows.count)
        var cells: [KeyCell] = []

        for (index, row) in rows.enumerated() {
            var x = sideMargin

            for (key, columns) in row {
                let frame = CGRect(
                    x: x, y: CGFloat(index) * rowHeight, width: columns * columnWidth, height: rowHeight
                )
                x = frame.maxX

                if let key {
                    cells.append(KeyCell(key: key, frame: frame))
                }
            }
        }

        return cells
    }

    static func findCell(nearest point: CGPoint, in cells: [KeyCell]) -> KeyCell? {
        cells.min { measureDistance(from: point, to: $0.frame) < measureDistance(from: point, to: $1.frame) }
    }

    /// Returns the point in the units of a SwipeDecoder.
    static func measureInKeys(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: (point.x - sideMargin) / (size.width - 2 * sideMargin) * 10,
            y: point.y / size.height * 4 - 0.5
        )
    }

    static func findVariants(of key: Key) -> [String] {
        if case .character(let character) = key {
            return variants[character] ?? []
        }

        return []
    }

    private static func makeRows(
        _ lines: [String],
        thirdRowKey: Key,
        otherKeys: KeySet,
        field: KeyField,
        hasGlobe: Bool
    ) -> [Row] {
        func makeCharacters(_ line: String, columns: Double) -> Row {
            line.map { (.character(String($0)), columns / Double(line.count)) }
        }

        let secondRowGap = (10 - Double(lines[1].count)) / 2
        return [
            makeCharacters(lines[0], columns: 10),
            [(nil, secondRowGap)] + makeCharacters(lines[1], columns: 10 - 2 * secondRowGap),
            [(thirdRowKey, 1.3), (nil, 0.2)] + makeCharacters(lines[2], columns: 7) + [(nil, 0.2), (.delete, 1.3)],
            makeLastRow(otherKeys: otherKeys, field: field, hasGlobe: hasGlobe),
        ]
    }

    private static func makeLastRow(otherKeys: KeySet, field: KeyField, hasGlobe: Bool) -> Row {
        let left: Row = [(.keys(otherKeys), 1.25)]
            + (hasGlobe ? [(.nextKeyboard, 1.25)] : [])
            + [(.keys(.emoji), 1.25)]
        let middle = hasGlobe ? 3.75 : 5

        return switch field {
        case .social where otherKeys == .numbers:
            left + [(.space, middle), (.character("@"), 1.25), (.character("#"), 1.25)]
        case .text, .social:
            left + [(.space, middle), (.enter, 2.5)]
        case .email:
            left + [(.space, middle - 2), (.character("@"), 1), (.character("."), 1), (.enter, 2.5)]
        case .url:
            left + [".", "/", ".com"].map { (.character($0), middle / 3) } + [(.enter, 2.5)]
        case .webSearch:
            left + [(.space, middle - 1), (.character("."), 1), (.enter, 2.5)]
        case .emojiSearch:
            [(.keys(.emoji), 2.5), (.space, 5), (.enter, 2.5)]
        }
    }

    private static func makePad(lastRowKey: Key?) -> [Row] {
        let digits = ["123", "456", "789"].map { line in
            line.map { (key: Key.character(String($0)) as Key?, columns: 10.0 / 3) }
        }
        return digits + [[(lastRowKey, 10 / 3), (.character("0"), 10 / 3), (.delete, 10 / 3)]]
    }

    private static func measureDistance(from point: CGPoint, to frame: CGRect) -> CGFloat {
        hypot(
            max(frame.minX - point.x, 0, point.x - frame.maxX),
            max(frame.minY - point.y, 0, point.y - frame.maxY)
        )
    }
}
