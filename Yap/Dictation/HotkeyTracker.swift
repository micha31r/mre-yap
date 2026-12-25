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

    init(hotkey: Hotkey) {
        self.hotkey = hotkey
    }

    mutating func handle(type: CGEventType, keyCode: UInt16, flags: CGEventFlags) -> Result {
        if isPaused {
            return Result(action: release())
        }

        switch type {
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

    private mutating func handleModifier(keyCode: UInt16, flags: CGEventFlags) -> Result {
        guard let modifierKey = hotkey.modifierKey, keyCode == hotkey.keyCode else {
            return Result()
        }

        let isDown = flags.rawValue & modifierKey.flag != 0

        // The fn key can open the emoji picker or switch the keyboard, so other apps
        // and macOS do not receive it.
        let isSwallowed = hotkey.keyCode == Hotkey.fn.keyCode

        if isDown && !isHeld && !hasOtherModifiers(flags) {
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

        if hotkey.modifierKey != nil {
            return Result(action: isHeld ? .interrupted : nil)
        }

        if keyCode != hotkey.keyCode {
            return Result()
        }

        // A held key repeats, and the repeats would type into the other app.
        if isHeld {
            return Result(isSwallowed: true)
        }

        if modifiers(in: flags).rawValue == hotkey.modifiers {
            isHeld = true
            return Result(action: .pressed, isSwallowed: true)
        }

        return Result()
    }

    private func modifiers(in flags: CGEventFlags) -> NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: UInt(flags.rawValue)).intersection(Hotkey.countedModifiers)
    }

    private func hasOtherModifiers(_ flags: CGEventFlags) -> Bool {
        let ownFlags: [UInt16: NSEvent.ModifierFlags] = [
            54: .command, 55: .command,
            58: .option, 61: .option,
            59: .control, 62: .control,
        ]
        let ownFlag = ownFlags[hotkey.keyCode] ?? []
        return !modifiers(in: flags).subtracting(ownFlag).isEmpty
    }
}
