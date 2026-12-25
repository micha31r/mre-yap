import AppKit
import Testing
@testable import Yap


struct HotkeyTrackerTests {
    private let fnDown = CGEventFlags.maskSecondaryFn
    private let optionSpace = Hotkey(
        keyCode: 49,
        modifiers: NSEvent.ModifierFlags.option.rawValue,
        keyName: "Space"
    )

    @Test func holdingFnPressesAndReleasesWithoutReachingOtherApps() {
        var tracker = HotkeyTracker(hotkey: .fn)
        let press = tracker.handle(type: .flagsChanged, keyCode: 63, flags: fnDown)
        let release = tracker.handle(type: .flagsChanged, keyCode: 63, flags: [])

        #expect(press == .init(action: .pressed, isSwallowed: true))
        #expect(release == .init(action: .released, isSwallowed: true))
    }

    @Test func anotherKeyInterruptsAModifierHotkeyAndStillTypes() {
        var tracker = HotkeyTracker(hotkey: .fn)
        _ = tracker.handle(type: .flagsChanged, keyCode: 63, flags: fnDown)
        let otherKey = tracker.handle(type: .keyDown, keyCode: 51, flags: fnDown)

        #expect(otherKey == .init(action: .interrupted, isSwallowed: false))
    }

    @Test func arrowKeysDoNotCountAsFn() {
        var tracker = HotkeyTracker(hotkey: .fn)
        let arrow = tracker.handle(type: .keyDown, keyCode: 123, flags: fnDown)

        #expect(arrow == .init())
    }

    @Test func aModifierHotkeyTellsLeftFromRight() throws {
        let rightOption = try #require(Hotkey.fromModifierKey(keyCode: 61))
        var tracker = HotkeyTracker(hotkey: rightOption)
        let leftFlags = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20)
        let rightFlags = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x40)

        #expect(tracker.handle(type: .flagsChanged, keyCode: 58, flags: leftFlags).action == nil)
        #expect(tracker.handle(type: .flagsChanged, keyCode: 61, flags: rightFlags).action == .pressed)
    }

    @Test func aShortcutIgnoresItsRepeatsAndOtherModifiers() {
        var tracker = HotkeyTracker(hotkey: optionSpace)
        let plain = tracker.handle(type: .keyDown, keyCode: 49, flags: [])
        let press = tracker.handle(type: .keyDown, keyCode: 49, flags: .maskAlternate)
        let repeated = tracker.handle(type: .keyDown, keyCode: 49, flags: .maskAlternate)
        let release = tracker.handle(type: .keyUp, keyCode: 49, flags: [])

        #expect(plain == .init())
        #expect(press == .init(action: .pressed, isSwallowed: true))
        #expect(repeated == .init(action: nil, isSwallowed: true))
        #expect(release == .init(action: .released, isSwallowed: true))
    }

    @Test func escapeOnlyCancelsDuringADictation() {
        var tracker = HotkeyTracker(hotkey: .fn)
        #expect(tracker.handle(type: .keyDown, keyCode: 53, flags: []) == .init())

        tracker.isEscapeCaptured = true
        let escape = tracker.handle(type: .keyDown, keyCode: 53, flags: [])
        #expect(escape == .init(action: .cancelled, isSwallowed: true))
    }

    @Test func pausingReleasesAHeldHotkeyOnce() {
        var tracker = HotkeyTracker(hotkey: .fn)
        _ = tracker.handle(type: .flagsChanged, keyCode: 63, flags: fnDown)
        tracker.isPaused = true

        #expect(tracker.handle(type: .keyDown, keyCode: 0, flags: []).action == .released)
        #expect(tracker.handle(type: .keyDown, keyCode: 0, flags: []).action == nil)
    }

    @Test func keysForTypingCannotBeTheHotkey() {
        #expect(Hotkey.fromKeyDown(keyCode: 0, flags: [], characters: "a") == nil)
        #expect(Hotkey.fromKeyDown(keyCode: 0, flags: .shift, characters: "A") == nil)
        #expect(Hotkey.fromModifierKey(keyCode: 56) == nil)
        #expect(Hotkey.fromKeyDown(keyCode: 96, flags: .function, characters: "")?.name == "F5")
        #expect(Hotkey.fromKeyDown(keyCode: 0, flags: [.command, .shift], characters: "a")?.name == "⇧⌘A")
    }
}
