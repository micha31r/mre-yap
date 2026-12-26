import AppKit
import SwiftUI


@main
struct YapApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Yap", image: "Logo") {
            MenuContent(model: appDelegate.model)
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                SettingsButton(model: appDelegate.model)
            }
            CommandGroup(before: .windowSize) {
                Button("Close") {
                    NSApplication.shared.keyWindow?.performClose(nil)
                }
                .keyboardShortcut("w")
            }
            CommandGroup(replacing: .help) {
            }
        }
    }
}


private struct SettingsButton: View {
    let model: AppModel

    var body: some View {
        Button("Settings…", action: model.openSettings)
            .keyboardShortcut(",")
    }
}


private struct MenuContent: View {
    let model: AppModel

    var body: some View {
        Button("Open Yap", action: model.openWindow)
        SettingsButton(model: model)
        Menu("Copy a recent text") {
            ForEach(model.recentTexts.texts.prefix(10)) { text in
                Button(shorten(text.text)) {
                    Paster.copy(text.text)
                }
            }
        }
        .disabled(!model.session.isLoggedIn || model.recentTexts.texts.isEmpty)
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
