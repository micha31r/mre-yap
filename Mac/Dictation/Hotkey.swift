import AppKit


nonisolated struct Hotkey: Codable, Equatable, Sendable {
    // Nil for several modifier keys without another key, such as ⌃⌥⇧.
    let keyCode: UInt16?

    // The flags of the modifier keys. Empty when the hotkey is a single modifier key.
    let modifiers: UInt

    let keyName: String

    static let fn = Hotkey(keyCode: 63, modifiers: 0, keyName: "fn")
    static let escapeKeyCode: UInt16 = 53
    static let countedModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift, .function]

    var modifierKey: ModifierKey? {
        keyCode.flatMap { ModifierKey.all[$0] }
    }

    var hasOnlyModifiers: Bool {
        keyCode == nil || modifierKey != nil
    }

    var name: String {
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)
        var symbols = ""

        if flags.contains(.function) {
            symbols += "fn "
        }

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
        let modifiers = findModifiers(in: flags, for: keyCode)
        let isFunctionKey = functionKeyNames[keyCode] != nil
        let hasShortcutModifier = !modifiers.isDisjoint(with: [.command, .option, .control, .function])

        if !isFunctionKey && !hasShortcutModifier {
            return nil
        }

        let keyName = functionKeyNames[keyCode]
            ?? navigationKeyNames[keyCode]
            ?? specialKeyNames[keyCode]
            ?? characters.uppercased()
        return Hotkey(keyCode: keyCode, modifiers: modifiers.rawValue, keyName: keyName)
    }

    /// Tells left from right for a single key, but not for several.
    static func fromModifiers(_ modifiers: NSEvent.ModifierFlags, lastKeyCode: UInt16) -> Hotkey {
        if let modifierKey = ModifierKey.all[lastKeyCode], modifierKey.modifier == modifiers {
            return Hotkey(keyCode: lastKeyCode, modifiers: 0, keyName: modifierKey.name)
        }

        return Hotkey(keyCode: nil, modifiers: modifiers.rawValue, keyName: "")
    }

    /// Leaves out fn for keys such as arrows, because macOS always sets its flag for them.
    static func findModifiers(in flags: NSEvent.ModifierFlags, for keyCode: UInt16) -> NSEvent.ModifierFlags {
        let modifiers = flags.intersection(countedModifiers)
        let alwaysHasFn = functionKeyNames[keyCode] != nil || navigationKeyNames[keyCode] != nil
        return alwaysHasFn ? modifiers.subtracting(.function) : modifiers
    }

    private static let functionKeyNames: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7",
        100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13",
        107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    private static let navigationKeyNames: [UInt16: String] = [
        115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]

    private static let specialKeyNames: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 76: "⌤",
    ]
}


/// A modifier key that works as a hotkey alone. Caps Lock is left out, because it stays on.
nonisolated struct ModifierKey: Sendable {
    let name: String
    let modifier: NSEvent.ModifierFlags

    // The bit that is set while this key is down. Left and right keys have their own.
    let flag: UInt64

    static let all: [UInt16: ModifierKey] = [
        63: ModifierKey(name: "fn", modifier: .function, flag: CGEventFlags.maskSecondaryFn.rawValue),
        54: ModifierKey(name: "Right ⌘", modifier: .command, flag: UInt64(NX_DEVICERCMDKEYMASK)),
        55: ModifierKey(name: "Left ⌘", modifier: .command, flag: UInt64(NX_DEVICELCMDKEYMASK)),
        56: ModifierKey(name: "Left ⇧", modifier: .shift, flag: UInt64(NX_DEVICELSHIFTKEYMASK)),
        60: ModifierKey(name: "Right ⇧", modifier: .shift, flag: UInt64(NX_DEVICERSHIFTKEYMASK)),
        58: ModifierKey(name: "Left ⌥", modifier: .option, flag: UInt64(NX_DEVICELALTKEYMASK)),
        61: ModifierKey(name: "Right ⌥", modifier: .option, flag: UInt64(NX_DEVICERALTKEYMASK)),
        59: ModifierKey(name: "Left ⌃", modifier: .control, flag: UInt64(NX_DEVICELCTLKEYMASK)),
        62: ModifierKey(name: "Right ⌃", modifier: .control, flag: UInt64(NX_DEVICERCTLKEYMASK)),
    ]
}
