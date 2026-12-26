import SwiftUI
import UIKit


/// What holding a key offers, such as accents or skin tones. The finger slides to one of
/// them and lets go.
final class KeyMenu: UIView {
    private(set) var selected: String

    private let items: [String]
    private let labels: [UILabel]
    private let itemWidth: CGFloat

    // Where the finger was at first, and the column of the character that it held.
    private let startX: CGFloat
    private let startColumn: Int

    /// Shows the menu above a key, with the character of the key closest to it.
    init(
        _ character: String,
        variants: [String],
        above key: CGRect,
        touchedAt startX: CGFloat,
        in view: UIView,
        makeTitle: (String) -> String = { $0 }
    ) {
        let margin: CGFloat = 4
        let padding: CGFloat = 5
        let count = CGFloat(variants.count + 1)
        itemWidth = min(42, (view.bounds.width - 2 * (margin + padding)) / count)
        let width = itemWidth * count + 2 * padding
        let x = min(max(key.midX - padding - itemWidth / 2, margin), view.bounds.width - margin - width)
        let startColumn = min(Int((key.midX - padding - x) / itemWidth), variants.count)
        self.startX = startX
        self.startColumn = startColumn

        // The first variants are the closest to the character.
        let columns = (0...variants.count).sorted {
            (abs($0 - startColumn), $1) < (abs($1 - startColumn), $0)
        }
        items = zip(columns, [character] + variants).sorted { $0.0 < $1.0 }.map(\.1)
        labels = items.map { _ in UILabel() }
        selected = character

        // Higher, and it would be cut off above the first row of keys.
        super.init(frame: CGRect(x: x, y: key.minY - 50, width: width, height: 48))
        isUserInteractionEnabled = false
        backgroundColor = UIColor(Color.key)
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)

        for (index, label) in labels.enumerated() {
            label.frame = CGRect(x: padding + CGFloat(index) * itemWidth, y: padding, width: itemWidth, height: 38)
            label.text = makeTitle(items[index])
            label.font = .systemFont(ofSize: 24)
            label.adjustsFontSizeToFitWidth = true
            label.textAlignment = .center
            label.textColor = UIColor(Color.ink)
            label.layer.cornerRadius = 8
            label.layer.cornerCurve = .continuous
            label.clipsToBounds = true
            addSubview(label)
        }

        view.addSubview(self)
        showSelected()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// Selects by how far the finger has moved, so that a finger that only trembles keeps
    /// the character.
    func select(at x: CGFloat) {
        let index = startColumn + Int(((x - startX) / itemWidth).rounded())
        selected = items[min(max(index, 0), items.count - 1)]
        showSelected()
    }

    private func showSelected() {
        for (item, label) in zip(items, labels) {
            label.backgroundColor = item == selected ? .systemGray4 : .clear
        }
    }
}
