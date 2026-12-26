import SwiftUI
import UIKit


/// The keys. UIKit keeps up with two fast thumbs, where buttons of SwiftUI miss touches.
struct Keys: UIViewRepresentable {
    let model: KeyboardModel

    func makeUIView(context: Context) -> KeyGrid {
        KeyGrid(model: model)
    }

    func updateUIView(_ grid: KeyGrid, context: Context) {}
}


final class KeyGrid: UIView {
    private struct Press {
        let touch: UITouch
        var key: Key
        var x: CGFloat
        var isMovingCursor = false
    }

    private let model: KeyboardModel
    private var cells: [KeyCell] = []
    private var caps: [KeyCap] = []
    private let bubble = KeyBubble()

    private var press: Press?
    private var hold: Task<Void, any Error>?

    init(model: KeyboardModel) {
        self.model = model
        super.init(frame: .zero)
        isMultipleTouchEnabled = true

        // A keyboard gets no touches where it is fully transparent, such as between its keys.
        backgroundColor = UIColor(white: 0.5, alpha: 0.01)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    // UIKit calls this again when something changes that it reads from the model.
    override func layoutSubviews() {
        super.layoutSubviews()
        let typing = model.typing
        let newCells = KeyLayout.makeCells(
            for: typing.keySet,
            extraCharacters: typing.extraCharacters,
            hasGlobe: model.needsGlobe,
            in: bounds.size
        )

        if newCells != cells {
            cells = newCells
            caps.forEach { $0.removeFromSuperview() }
            caps = cells.map { KeyCap(cell: $0) }
            caps.forEach(addSubview)
            accessibilityElements = caps
        }

        for (cell, cap) in zip(cells, caps) {
            cap.show(typing, isPressed: cell.key == press?.key, isBlank: press?.isMovingCursor == true)
        }

        showBubble()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)

        if newWindow == nil {
            cancelPress()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            // The next key often goes down before the other thumb lets go of the last one.
            finishPress()
            startPress(touch)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard var press, touches.contains(press.touch) else {
            return
        }

        let point = press.touch.location(in: self)

        if press.isMovingCursor {
            let characterCount = Int((point.x - press.x) / 9)
            press.x += CGFloat(characterCount) * 9

            if characterCount != 0 {
                model.typing.moveCursor(by: characterCount)
            }
        } else if case .character = press.key,
                  let key = KeyLayout.findCell(nearest: point, in: cells)?.key,
                  case .character = key {
            press.key = key
        }

        self.press = press
        setNeedsLayout()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press, touches.contains(press.touch) {
            finishPress()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press, touches.contains(press.touch) {
            cancelPress()
        }
    }

    private func startPress(_ touch: UITouch) {
        layoutIfNeeded()
        let point = touch.location(in: self)

        guard let key = KeyLayout.findCell(nearest: point, in: cells)?.key else {
            return
        }

        UIDevice.current.playInputClick()
        press = Press(touch: touch, key: key, x: point.x)
        setNeedsLayout()

        switch key {
        case .shift, .keys:
            model.press(key)
        case .delete:
            model.press(key)
            hold = Task { [model] in
                try await Task.sleep(for: .seconds(0.4))

                for count in 1... {
                    if count <= 20 {
                        model.press(.delete)
                        try await Task.sleep(for: .seconds(0.1))
                    } else {
                        model.typing.deleteWord()
                        try await Task.sleep(for: .seconds(0.3))
                    }
                }
            }
        case .space:
            hold = Task { [weak self] in
                try await Task.sleep(for: .seconds(0.4))
                self?.press?.isMovingCursor = true
                self?.setNeedsLayout()
            }
        case .character, .nextKeyboard, .enter:
            break
        }
    }

    private func finishPress() {
        guard let press else {
            return
        }

        cancelPress()

        switch press.key {
        case .character, .nextKeyboard, .enter:
            model.press(press.key)
        case .space where !press.isMovingCursor:
            model.press(press.key)
        case .space, .shift, .keys, .delete:
            break
        }
    }

    private func cancelPress() {
        press = nil
        hold?.cancel()
        setNeedsLayout()
    }

    private func showBubble() {
        guard case .character = press?.key, let index = cells.firstIndex(where: { $0.key == press?.key }) else {
            bubble.removeFromSuperview()
            return
        }

        bubble.show(caps[index], in: self)
    }
}


/// One key.
private final class KeyCap: UILabel {
    private let key: Key

    init(cell: KeyCell) {
        key = cell.key
        super.init(frame: cell.frame.insetBy(dx: 3, dy: cell.frame.height * 0.107))
        backgroundColor = UIColor(Color.key)
        textColor = UIColor(Color.ink)
        textAlignment = .center
        layer.cornerRadius = 8.5
        layer.cornerCurve = .continuous
        clipsToBounds = true
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ typing: Typing, isPressed: Bool, isBlank: Bool) {
        switch key {
        case .character(let character):
            let isCapital = typing.shift != .off
            show(isCapital ? character.uppercased() : character, size: isCapital ? 23 : 25)
        case .shift:
            let icon = switch typing.shift {
            case .off: "shift"
            case .on: "shift.fill"
            case .locked: "capslock.fill"
            }
            showIcon(icon, name: "shift")
        case .delete:
            showIcon("delete.left", name: "delete")
        case .keys(let keySet):
            switch keySet {
            case .letters:
                show("ABC", size: 17, name: "letters")
            case .numbers:
                show("123", size: 17, name: "numbers")
            case .symbols:
                show("#+=", size: 15, name: "symbols")
            }
        case .nextKeyboard:
            showIcon("globe", name: "Next keyboard")
        case .space:
            show("", size: 17, name: "space")
        case .enter:
            if let title = typing.enterTitle {
                show(title, size: 17)
            } else {
                showIcon("return", name: "return")
            }
        }

        if case .character = key {
            alpha = 1
        } else {
            alpha = isPressed && !isBlank ? 0.6 : 1
        }

        textColor = isBlank ? .clear : UIColor(Color.ink)
    }

    private func show(_ title: String, size: CGFloat, name: String? = nil) {
        font = .systemFont(ofSize: size)
        text = title
        accessibilityLabel = name ?? title
    }

    private func showIcon(_ icon: String, name: String) {
        let image = UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18))
        attributedText = NSAttributedString(attachment: NSTextAttachment(image: image!))
        accessibilityLabel = name
    }
}


/// The large letter above the finger.
private final class KeyBubble: UIView {
    private let label = UILabel()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(Color.key)
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)
        label.textAlignment = .center
        label.textColor = UIColor(Color.ink)
        label.font = .systemFont(ofSize: 36)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ cap: UILabel, in grid: UIView) {
        let size = CGSize(width: cap.frame.width + 20, height: 54)
        let x = min(max(cap.frame.midX - size.width / 2, 4), grid.bounds.width - size.width - 4)
        frame = CGRect(origin: CGPoint(x: x, y: cap.frame.minY - size.height - 2), size: size)
        label.frame = bounds
        label.text = cap.text
        grid.addSubview(self)
    }
}
