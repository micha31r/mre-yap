import CoreGraphics


enum KeySet {
    case letters
    case numbers
    case symbols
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


struct KeyCell: Equatable {
    let key: Key

    // Cells touch each other, so there is nothing to hit between two keys.
    let frame: CGRect
}


/// Places the keys like iOS does on its English keyboard.
enum KeyLayout {
    static let letters = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let numbers = ["1234567890", "-/:;()$&@\"", ".,?!'"]
    private static let symbols = ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"]

    private static let sideMargin = 4.0

    /// Returns the cells of four rows. The extra characters are next to the space bar.
    static func makeCells(
        for keySet: KeySet,
        extraCharacters: String,
        hasGlobe: Bool,
        in size: CGSize
    ) -> [KeyCell] {
        let rows = makeRows(for: keySet, extraCharacters: extraCharacters, hasGlobe: hasGlobe)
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

    // Each row is 10 columns wide. A gap has no key.
    private static func makeRows(
        for keySet: KeySet,
        extraCharacters: String,
        hasGlobe: Bool
    ) -> [[(key: Key?, columns: Double)]] {
        let (lines, thirdRowKey, otherKeys): ([String], Key, KeySet) = switch keySet {
        case .letters: (letters, .shift, .numbers)
        case .numbers: (numbers, .keys(.symbols), .letters)
        case .symbols: (symbols, .keys(.numbers), .letters)
        }

        func makeCharacters(_ line: String, columns: Double) -> [(key: Key?, columns: Double)] {
            line.map { (.character(String($0)), columns / Double(line.count)) }
        }

        let secondRowGap = (10 - Double(lines[1].count)) / 2
        let extraColumns = Double(extraCharacters.count)
        return [
            makeCharacters(lines[0], columns: 10),
            [(nil, secondRowGap)] + makeCharacters(lines[1], columns: 10 - 2 * secondRowGap),
            [(thirdRowKey, 1.3), (nil, 0.2)] + makeCharacters(lines[2], columns: 7) + [(nil, 0.2), (.delete, 1.3)],
            (hasGlobe ? [(.keys(otherKeys), 1.25), (.nextKeyboard, 1.25)] : [(.keys(otherKeys), 2.5)])
                + [(.space, 5 - extraColumns)] + makeCharacters(extraCharacters, columns: extraColumns)
                + [(.enter, 2.5)],
        ]
    }

    private static func measureDistance(from point: CGPoint, to frame: CGRect) -> CGFloat {
        hypot(
            max(frame.minX - point.x, 0, point.x - frame.maxX),
            max(frame.minY - point.y, 0, point.y - frame.maxY)
        )
    }
}
