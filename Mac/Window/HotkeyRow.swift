import AppKit
import SwiftUI


struct HotkeyRow: View {
    let model: AppModel

    @State private var isChoosing = false

    var body: some View {
        SettingRow(title: "Hotkey", description: Text("Press twice to talk hands-free. Esc to cancel.")) {
            HotkeyButton(model: model, isChoosing: $isChoosing)
        }
    }
}


/// Shows the hotkey. A click on it waits for other keys.
struct HotkeyButton: View {
    let model: AppModel
    @Binding var isChoosing: Bool

    @State private var keyListener: Any?
    @State private var heldModifiers: NSEvent.ModifierFlags = []
    @State private var choice: Hotkey?

    private static let returnKeyCode: UInt16 = 36

    var body: some View {
        Group {
            if isChoosing {
                HStack(spacing: 8) {
                    Text(choice?.name ?? "Press any keys")
                        .fontWeight(.medium)
                        .foregroundStyle(choice == nil ? Color.faded : Color.ink)
                        .lineLimit(1)
                        .padding(.trailing, 4)
                    Button("Cancel", action: stopChoosing)
                        .buttonStyle(.pill())
                    Button("Confirm", action: confirm)
                        .buttonStyle(.pill(.ink))
                        .disabled(choice == nil)
                }
            } else {
                Button(model.preferences.hotkey.name, action: startChoosing)
                    .buttonStyle(.pill())
                    .help("Change the hotkey")
                    .accessibilityLabel("Change hotkey, \(model.preferences.hotkey.name)")
            }
        }
        .fixedSize()
        .onDisappear(perform: stopChoosing)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopChoosing()
        }
    }

    private func startChoosing() {
        isChoosing = true
        heldModifiers = []
        choice = nil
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

    private func confirm() {
        if let choice {
            model.changeHotkey(to: choice)
            stopChoosing()
        }
    }

    private func choose(from event: NSEvent) {
        if event.type == .flagsChanged {
            chooseModifiers(from: event)
            return
        }

        if event.isARepeat {
            return
        }

        if event.keyCode == Hotkey.escapeKeyCode {
            stopChoosing()
            return
        }

        if event.keyCode == Self.returnKeyCode && heldModifiers.isEmpty && choice != nil {
            confirm()
            return
        }

        let hotkey = Hotkey.fromKeyDown(
            keyCode: event.keyCode,
            flags: event.modifierFlags,
            characters: event.charactersIgnoringModifiers ?? ""
        )

        if let hotkey {
            choice = hotkey
        } else {
            NSSound.beep()
        }
    }

    // Every key that is added counts, and the choice stays when they come back up.
    private func chooseModifiers(from event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(Hotkey.countedModifiers)

        if modifiers.isStrictSuperset(of: heldModifiers) {
            choice = Hotkey.fromModifiers(modifiers, lastKeyCode: event.keyCode)
        }

        heldModifiers = modifiers
    }
}
