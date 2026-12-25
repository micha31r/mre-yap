import AppKit
import SwiftUI


@main
struct YapApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Yap", systemImage: "waveform") {
            MenuContent(model: appDelegate.model)
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…", action: appDelegate.model.openWindow)
                    .keyboardShortcut(",")
            }
        }
    }
}


private struct MenuContent: View {
    let model: AppModel

    var body: some View {
        Button("Open Yap", action: model.openWindow)
        Menu("Copy a recent text") {
            ForEach(Array(model.recentTexts.texts.enumerated()), id: \.offset) { _, text in
                Button(shorten(text)) {
                    Paster.copy(text)
                }
            }
        }
        .disabled(model.recentTexts.texts.isEmpty)
        Divider()
        Button("Quit Yap") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func shorten(_ text: String) -> String {
        let line = text.replacing(/\s+/, with: " ")
        return line.count > 50 ? line.prefix(50) + "…" : line
    }
}


final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The tests run inside the app and drive its parts themselves.
        if NSClassFromString("XCTestCase") == nil {
            model.start()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        model.openWindow()
        return false
    }
}
