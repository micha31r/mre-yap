import AppKit
import SwiftUI


struct HotkeyRow: View {
    let model: AppModel

    @State private var isChoosing = false
    @State private var keyListener: Any?

    // A modifier key becomes the hotkey when it comes back up without another key.
    @State private var heldModifierKeyCode: UInt16?

    var body: some View {
        LabeledContent {
            if isChoosing {
                Text("Press a key…")
                    .foregroundStyle(.secondary)
                Button("Cancel", action: stopChoosing)
            } else {
                Text(model.preferences.hotkey.name)
                Button("Change", action: startChoosing)
            }
        } label: {
            Text("Hotkey")
            Text(hint)
        }
        .onDisappear(perform: stopChoosing)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopChoosing()
        }
    }

    private var hint: String {
        if isChoosing {
            return "Use fn, ⌘, ⌥ or ⌃ alone, a function key, or a shortcut such as ⌥Space."
        }

        return "Hold it to speak, and let go to finish. Esc cancels."
    }

    private func startChoosing() {
        isChoosing = true
        heldModifierKeyCode = nil
        model.hotkeyMonitor.updateTracker { $0.isPaused = true }
        keyListener = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            choose(from: event)
            return nil
        }
    }

    private func stopChoosing() {
        guard isChoosing else {
            return
        }

        isChoosing = false
        model.hotkeyMonitor.updateTracker { $0.isPaused = false }

        if let keyListener {
            NSEvent.removeMonitor(keyListener)
        }

        keyListener = nil
    }

    private func choose(from event: NSEvent) {
        if event.type == .flagsChanged {
            chooseModifierKey(from: event)
            return
        }

        heldModifierKeyCode = nil

        if event.keyCode == Hotkey.escapeKeyCode {
            stopChoosing()
            return
        }

        let hotkey = Hotkey.fromKeyDown(
            keyCode: event.keyCode,
            flags: event.modifierFlags,
            characters: event.charactersIgnoringModifiers ?? ""
        )
        save(hotkey)
    }

    private func chooseModifierKey(from event: NSEvent) {
        guard let modifierKey = ModifierKey.all[event.keyCode] else {
            heldModifierKeyCode = nil
            return
        }

        let isDown = UInt64(event.modifierFlags.rawValue) & modifierKey.flag != 0

        if isDown {
            heldModifierKeyCode = event.keyCode
        } else if heldModifierKeyCode == event.keyCode {
            save(Hotkey.fromModifierKey(keyCode: event.keyCode))
        }
    }

    private func save(_ hotkey: Hotkey?) {
        guard let hotkey else {
            NSSound.beep()
            return
        }

        model.changeHotkey(to: hotkey)
        stopChoosing()
    }
}
