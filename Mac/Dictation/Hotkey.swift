import AppKit


nonisolated struct Hotkey: Codable, Equatable, Sendable {
    let keyCode: UInt16

    // The Command, Option, Control and Shift flags held with the key. Empty when the
    // hotkey is itself a modifier key.
    let modifiers: UInt

    let keyName: String

    static let fn = Hotkey(keyCode: 63, modifiers: 0, keyName: "fn")
    static let escapeKeyCode: UInt16 = 53
    static let countedModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    var modifierKey: ModifierKey? {
        ModifierKey.all[keyCode]
    }

    var name: String {
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
        var symbols = ""

        if flags.contains(.control) {
            symbols += "⌃"
        }

        if flags.contains(.option) {
            symbols += "⌥"
        }

        if flags.contains(.shift) {
            symbols += "⇧"
        }

        if flags.contains(.command) {
            symbols += "⌘"
        }

        return symbols + keyName
    }

    /// Returns nil for a key that people need for typing, such as a letter on its own.
    static func fromKeyDown(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String) -> Hotkey? {
        let modifiers = flags.intersection(countedModifiers)
        let isFunctionKey = functionKeyNames[keyCode] != nil
        let hasShortcutModifier = !modifiers.isDisjoint(with: [.command, .option, .control])

        if !isFunctionKey && !hasShortcutModifier {
            return nil
        }

        let keyName = functionKeyNames[keyCode] ?? specialKeyNames[keyCode] ?? characters.uppercased()
        return Hotkey(keyCode: keyCode, modifiers: modifiers.rawValue, keyName: keyName)
    }

    static func fromModifierKey(keyCode: UInt16) -> Hotkey? {
        guard let modifierKey = ModifierKey.all[keyCode] else {
            return nil
        }

        return Hotkey(keyCode: keyCode, modifiers: 0, keyName: modifierKey.name)
    }

    private static let functionKeyNames: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7",
        100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13",
        107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    private static let specialKeyNames: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
}


/// A modifier key that works as a hotkey alone. Shift and Caps Lock are left out,
/// because people hold or press them while typing.
nonisolated struct ModifierKey: Sendable {
    let name: String

    // The bit that is set while this key is down. Left and right keys have their own.
    let flag: UInt64

    static let all: [UInt16: ModifierKey] = [
        63: ModifierKey(name: "fn", flag: CGEventFlags.maskSecondaryFn.rawValue),
        54: ModifierKey(name: "Right ⌘", flag: UInt64(NX_DEVICERCMDKEYMASK)),
        55: ModifierKey(name: "Left ⌘", flag: UInt64(NX_DEVICELCMDKEYMASK)),
        58: ModifierKey(name: "Left ⌥", flag: UInt64(NX_DEVICELALTKEYMASK)),
        61: ModifierKey(name: "Right ⌥", flag: UInt64(NX_DEVICERALTKEYMASK)),
        59: ModifierKey(name: "Left ⌃", flag: UInt64(NX_DEVICELCTLKEYMASK)),
        62: ModifierKey(name: "Right ⌃", flag: UInt64(NX_DEVICERCTLKEYMASK)),
    ]
}
