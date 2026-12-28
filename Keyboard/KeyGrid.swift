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

        // Two cells can have the same key, such as the full stop in an email box.
        var cell: KeyCell
        var x: CGFloat

        // For a finger that slides from 123 to a number, and then wants the letters again.
        var previousKeySet: KeySet?
        var isMovingCursor = false
        var menu: KeyMenu?

        // Where the finger went, and whether it draws a word.
        var path: [CGPoint] = []
        var isSwipe = false
    }

    // How far a finger moves before it draws a word, in key widths. Less is an imprecise tap, or
    // after a tapped letter, a slide to the key next to it.
    private static let shortestSwipe = 0.75
    private static let shortestSwipeInsideWord = 1.3

    private let model: KeyboardModel
    private var cells: [KeyCell] = []
    private var caps: [KeyCap] = []
    private let bubble = KeyBubble()
    private let trail = SwipeTrail()

    private var isPad: Bool {
        model.typing.keySet == .numberPad || model.typing.keySet == .decimalPad
    }

    private var press: Press?
    private var hold: Task<Void, any Error>?

    // Held down while the other thumb types capitals.
    private var shiftTouch: UITouch?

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
            field: model.emoji.query == nil ? typing.field : .emojiSearch,
            hasGlobe: model.needsGlobe,
            decimalSeparator: Locale.current.decimalSeparator ?? ".",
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
            let isPressed = cell == press?.cell && press?.isSwipe == false
            cap.show(model, isPressed: isPressed, isBlank: press?.isMovingCursor == true)
        }

        showBubble()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)

        if newWindow == nil {
            cancelPress()
            releaseShift()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            // The next key often goes down before the other thumb lets go of the last one.
            finishPress()

            if shiftTouch != nil {
                model.typing.holdShift()
            }

            startPress(touch)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard var press, touches.contains(press.touch) else {
            return
        }

        let point = press.touch.location(in: self)
        press.path += (event?.coalescedTouches(for: press.touch) ?? [press.touch]).map { $0.location(in: self) }
        press.isSwipe = press.isSwipe || isSwipe(press)

        if press.isSwipe {
            hold?.cancel()
            trail.show(press.path, in: self)
        } else if let menu = press.menu {
            menu.select(at: point.x)
        } else if press.isMovingCursor {
            let characterCount = Int((point.x - press.x) / 9)
            press.x += CGFloat(characterCount) * 9

            if characterCount != 0 {
                model.typing.moveCursor(by: characterCount)
            }
        } else if let cell = findCell(at: point), cell != press.cell, canSlide(from: press.cell.key, to: cell.key) {
            press.cell = cell
            holdForMenu(cell)
        }

        self.press = press
        setNeedsLayout()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press, touches.contains(press.touch) {
            finishPress()
        }

        if let shiftTouch, touches.contains(shiftTouch) {
            releaseShift()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let press, touches.contains(press.touch) {
            cancelPress()
        }

        if let shiftTouch, touches.contains(shiftTouch) {
            releaseShift()
        }
    }

    private func findCell(at point: CGPoint) -> KeyCell? {
        let cell = KeyLayout.findCell(nearest: point, in: cells)

        // A number pad can have a corner without a key.
        return isPad && cell?.frame.insetBy(dx: -8, dy: -8).contains(point) != true ? nil : cell
    }

    private func isSwipe(_ press: Press) -> Bool {
        guard case .character(let character) = press.path.first.flatMap(findCell)?.key, character.first!.isLetter,
              press.previousKeySet == nil, press.menu == nil, model.emoji.query == nil, model.typing.canSwipe else {
            return false
        }

        let path = press.path.map { KeyLayout.measureInKeys($0, in: bounds.size) }

        return SwipeDecoder.measure([path[0], path.last!]) >= Self.shortestSwipe
            && (!model.typing.isInsideWord || SwipeDecoder.measure(path) >= Self.shortestSwipeInsideWord)
    }

    private func canSlide(from key: Key, to other: Key) -> Bool {
        guard case .character = other else {
            return false
        }

        return switch key {
        case .character, .shift, .keys: true
        case .delete, .nextKeyboard, .space, .enter: false
        }
    }

    private func startPress(_ touch: UITouch) {
        layoutIfNeeded()
        let point = touch.location(in: self)

        guard let cell = findCell(at: point) else {
            return
        }

        let key = cell.key
        model.click()
        press = Press(touch: touch, cell: cell, x: point.x, path: [point])
        setNeedsLayout()

        switch key {
        case .shift:
            shiftTouch = touch
            model.press(key)
        case .keys:
            press?.previousKeySet = model.typing.keySet
            model.press(key)
        case .delete:
            model.press(key)
            hold = Task { [model] in
                try await Task.sleep(for: .seconds(0.4))

                for count in 1... {
                    if count <= 20 {
                        model.press(.delete)
                        try await Task.sleep(for: .seconds(0.1))
                    } else if model.emoji.query != nil {
                        break
                    } else {
                        model.typing.deleteWord()
                        try await Task.sleep(for: .seconds(0.3))
                    }

                    model.click()
                }
            }
        case .character:
            holdForMenu(cell)
        case .space where model.emoji.query == nil:
            hold = Task { [weak self] in
                try await Task.sleep(for: .seconds(0.4))
                self?.press?.isMovingCursor = true
                self?.setNeedsLayout()
            }
        case .space, .nextKeyboard, .enter:
            break
        }
    }

    private func holdForMenu(_ cell: KeyCell) {
        let variants = model.emoji.query == nil && !isPad ? KeyLayout.findVariants(of: cell.key) : []
        hold?.cancel()

        guard case .character(let character) = cell.key, !variants.isEmpty else {
            return
        }

        hold = Task { [weak self] in
            try await Task.sleep(for: .seconds(0.4))

            if let self, let touch = press?.touch, let index = cells.firstIndex(of: cell) {
                press?.menu = KeyMenu(
                    character,
                    variants: variants,
                    above: caps[index].frame,
                    touchedAt: touch.location(in: self).x,
                    in: self,
                    makeTitle: model.typing.applyShift
                )
                setNeedsLayout()
            }
        }
    }

    private func finishPress() {
        guard let press else {
            return
        }

        cancelPress()

        if press.isSwipe {
            model.typing.swipe(press.path.map { KeyLayout.measureInKeys($0, in: bounds.size) })
            return
        }

        if let menu = press.menu {
            model.typing.typeExactly(menu.selected)
            return
        }

        switch press.cell.key {
        case .character:
            model.press(press.cell.key)

            if let keySet = press.previousKeySet {
                model.press(.keys(keySet))
            }
        case .nextKeyboard, .enter:
            model.press(press.cell.key)
        case .space where !press.isMovingCursor:
            model.press(press.cell.key)
        case .space, .shift, .keys, .delete:
            break
        }
    }

    private func cancelPress() {
        press?.menu?.removeFromSuperview()
        trail.hide()
        press = nil
        hold?.cancel()
        setNeedsLayout()
    }

    private func releaseShift() {
        shiftTouch = nil

        // The letter under the other thumb is only typed when that lets go.
        model.typing.releaseShift(isTyping: press != nil)
    }

    private func showBubble() {
        guard let press, case .character = press.cell.key, press.menu == nil, !press.isSwipe, !isPad,
              let index = cells.firstIndex(of: press.cell) else {
            bubble.removeFromSuperview()
            return
        }

        bubble.show(caps[index], in: self)
    }
}


/// One key.
private final class KeyCap: UILabel {
    private let key: Key

    // As on the dial of a phone. The space keeps the 1 as high as the 2.
    private static let padLetters = [
        "1": " ", "2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL", "6": "MNO", "7": "PQRS", "8": "TUV", "9": "WXYZ",
    ]

    init(cell: KeyCell) {
        key = cell.key
        super.init(frame: cell.frame.insetBy(dx: 3, dy: cell.frame.height * 0.107))
        textAlignment = .center
        numberOfLines = 2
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

    func show(_ model: KeyboardModel, isPressed: Bool, isBlank: Bool) {
        let typing = model.typing
        let isPad = typing.keySet == .numberPad || typing.keySet == .decimalPad
        var background = UIColor(Color.key)
        var foreground = UIColor(Color.ink)

        switch key {
        case .character(let character) where isPad:
            showDigit(character)
        case .character(let character):
            let title = model.emoji.query == nil ? typing.applyShift(to: character) : character
            show(title, size: title.count > 1 ? 17 : title == character ? 25 : 23)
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
            case .emoji:
                showIcon("face.smiling", name: "emoji")
            case .numberPad, .decimalPad:
                break
            }
        case .nextKeyboard:
            showIcon("globe", name: "Next keyboard")
        case .space:
            show("Yap", size: 17, name: "space")
        case .enter:
            let returnKey = model.emoji.query == nil
                ? typing.returnKey
                : Typing.ReturnKey(icon: "checkmark", name: "done", isBlue: true)
            showIcon(returnKey.icon, name: returnKey.name)

            if !returnKey.isEnabled {
                (background, foreground) = (.systemGray4, .systemGray)
            } else if returnKey.isBlue {
                (background, foreground) = (.systemBlue, .white)
            }
        }

        // Around the zero of a number pad, iOS shows no keys.
        if isPad, key == .delete || key == .nextKeyboard || key == .character(Locale.current.decimalSeparator ?? ".") {
            background = .clear
        }

        let isLetter = if case .character = key { !isPad } else { false }
        alpha = isPressed && !isBlank && !isLetter ? 0.6 : 1
        backgroundColor = background
        textColor = isBlank ? .clear : foreground
    }

    private func showDigit(_ digit: String) {
        let title = NSMutableAttributedString(string: digit, attributes: [.font: UIFont.systemFont(ofSize: 25)])

        if let letters = Self.padLetters[digit] {
            title.append(
                NSAttributedString(
                    string: "\n\(letters)",
                    attributes: [.font: UIFont.systemFont(ofSize: 10, weight: .bold), .kern: 2]
                )
            )
        }

        attributedText = title
        accessibilityLabel = digit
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


/// The end of the line that a finger draws.
private final class SwipeTrail: UIView {
    // About a quarter of a second.
    private static let pointCount = 30

    override class var layerClass: AnyClass {
        CAShapeLayer.self
    }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        let layer = layer as! CAShapeLayer
        layer.fillColor = nil
        layer.lineWidth = 7
        layer.lineCap = .round
        layer.lineJoin = .round
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ path: [CGPoint], in grid: UIView) {
        if superview == nil {
            grid.addSubview(self)
        }

        let line = UIBezierPath()
        line.move(to: path.suffix(Self.pointCount).first!)
        path.suffix(Self.pointCount).dropFirst().forEach(line.addLine)
        let layer = layer as! CAShapeLayer
        layer.strokeColor = UIColor(Color.brand).withAlphaComponent(0.7).resolvedColor(with: traitCollection).cgColor
        layer.path = line.cgPath
        self.layer.removeAllAnimations()
        alpha = 1
    }

    func hide() {
        guard superview != nil else {
            return
        }

        UIView.animate(withDuration: 0.2) {
            self.alpha = 0
        } completion: { isDone in
            if isDone {
                self.removeFromSuperview()
            }
        }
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
        label.adjustsFontSizeToFitWidth = true
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ cap: UILabel, in grid: UIView) {
        let size = CGSize(width: cap.frame.width + 20, height: 48)
        let x = min(max(cap.frame.midX - size.width / 2, 4), grid.bounds.width - size.width - 4)
        frame = CGRect(origin: CGPoint(x: x, y: cap.frame.minY - size.height - 2), size: size)
        label.frame = bounds
        label.text = cap.text
        grid.addSubview(self)
    }
}
