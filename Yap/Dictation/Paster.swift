import AppKit


/// Types text into the focused app by pasting it, then puts the clipboard back.
enum Paster {
    // Clipboard managers skip an item with this type.
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    // Apps read the clipboard some time after they receive Command-V.
    private static let restoreDelay = Duration.milliseconds(600)

    private static let vKeyCode: CGKeyCode = 9

    static func paste(_ text: String) async {
        let pasteboard = NSPasteboard.general
        let savedItems = copyItems(of: pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: transientType)
        let changeCount = pasteboard.changeCount

        pressCommandV()

        // Runs to the end even when the dictation is cancelled, so that the person's
        // clipboard always comes back.
        await Task {
            try? await Task.sleep(for: restoreDelay)
        }.value

        // Something else was copied in the meantime, so keep that instead.
        if pasteboard.changeCount != changeCount {
            return
        }

        pasteboard.clearContents()
        pasteboard.writeObjects(savedItems)
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    // An item belongs to its pasteboard until the next change, so the data is copied.
    private static func copyItems(of pasteboard: NSPasteboard) -> [NSPasteboardItem] {
        let items = pasteboard.pasteboardItems ?? []
        return items.map { item in
            let copiedItem = NSPasteboardItem()

            for type in item.types {
                if let data = item.data(forType: type) {
                    copiedItem.setData(data, forType: type)
                }
            }

            return copiedItem
        }
    }

    // A private source keeps keys that are still held out of the shortcut.
    private static func pressCommandV() {
        let source = CGEventSource(stateID: .privateState)

        for isKeyDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: isKeyDown)
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
    }
}
