import AppKit


/// Turns keyboard events into hotkey actions, and says which events other apps
/// should not receive.
nonisolated struct HotkeyTracker: Sendable {
    enum Action: Equatable {
        case pressed
        case released
        case cancelled

        // Another key went down while a modifier hotkey was held, so the person may be
        // using a shortcut such as fn+Delete.
        case interrupted
    }

    struct Result: Equatable {
        var action: Action?
        var isSwallowed = false
    }

    var hotkey: Hotkey

    // Off while the person chooses a new hotkey.
    var isPaused = false

    // On while Escape should cancel a dictation instead of reaching other apps.
    var isEscapeCaptured = false

    private var isHeld = false

    private var heldModifiers: NSEvent.ModifierFlags = []

    init(hotkey: Hotkey) {
        self.hotkey = hotkey
    }

    mutating func handle(type: CGEventType, keyCode: UInt16, flags: CGEventFlags) -> Result {
        let earlierModifiers = heldModifiers

        if type == .flagsChanged {
            heldModifiers = NSEvent.ModifierFlags(rawValue: UInt(flags.rawValue)).intersection(Hotkey.countedModifiers)
        }

        if isPaused {
            return Result(action: release())
        }

        switch type {
        case .flagsChanged where hotkey.keyCode == nil:
            return Result(action: compareModifiers(with: earlierModifiers))
        case .flagsChanged:
            return handleModifier(keyCode: keyCode, flags: flags)
        case .keyDown:
            return handleKeyDown(keyCode: keyCode, flags: flags)
        case .keyUp where isHeld && keyCode == hotkey.keyCode:
            return Result(action: release(), isSwallowed: true)
        default:
            return Result()
        }
    }

    /// Ends a press whose release may have been missed.
    mutating func release() -> Action? {
        if !isHeld {
            return nil
        }

        isHeld = false
        return .released
    }

    private mutating func compareModifiers(with earlierModifiers: NSEvent.ModifierFlags) -> Action? {
        let hotkeyModifiers = NSEvent.ModifierFlags(rawValue: hotkey.modifiers)

        if isHeld {
            return heldModifiers.isSuperset(of: hotkeyModifiers) ? nil : release()
        }

        // Only a key that goes down is a press, and not one that leaves these when it comes up.
        guard heldModifiers == hotkeyModifiers, earlierModifiers.isStrictSubset(of: hotkeyModifiers) else {
            return nil
        }

        isHeld = true
        return .pressed
    }

    private mutating func handleModifier(keyCode: UInt16, flags: CGEventFlags) -> Result {
        guard let modifierKey = hotkey.modifierKey, keyCode == hotkey.keyCode else {
            return Result()
        }

        let isDown = flags.rawValue & modifierKey.flag != 0

        // The fn key can open the emoji picker or switch the keyboard, so other apps
        // and macOS do not receive it.
        let isSwallowed = hotkey == .fn

        if isDown && !isHeld && heldModifiers == modifierKey.modifier {
            isHeld = true
            return Result(action: .pressed, isSwallowed: isSwallowed)
        }

        if !isDown && isHeld {
            return Result(action: release(), isSwallowed: isSwallowed)
        }

        return Result()
    }

    private mutating func handleKeyDown(keyCode: UInt16, flags: CGEventFlags) -> Result {
        if keyCode == Hotkey.escapeKeyCode && isEscapeCaptured {
            return Result(action: .cancelled, isSwallowed: true)
        }

        if hotkey.hasOnlyModifiers {
            return Result(action: isHeld ? .interrupted : nil)
        }

        if keyCode != hotkey.keyCode {
            return Result()
        }

        // A held key repeats, and the repeats would type into the other app.
        if isHeld {
            return Result(isSwallowed: true)
        }

        let modifiers = Hotkey.findModifiers(in: NSEvent.ModifierFlags(rawValue: UInt(flags.rawValue)), for: keyCode)

        if modifiers.rawValue == hotkey.modifiers {
            isHeld = true
            return Result(action: .pressed, isSwallowed: true)
        }

        return Result()
    }
}
