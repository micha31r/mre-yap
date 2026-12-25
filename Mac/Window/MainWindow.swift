import AppKit
import SwiftUI


/// The app's normal window. Yap is in the Dock only while this window is open.
final class MainWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow

    init(model: AppModel) {
        let content = NSHostingController(rootView: MainView(model: model))
        window = NSWindow(contentViewController: content)
        window.title = "Yap"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.setContentSize(CGSize(width: 860, height: 600))
        window.contentMinSize = CGSize(width: 680, height: 480)
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("Main")
        super.init()
        window.delegate = self
    }

    func open() {
        NSApplication.shared.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }

    func windowWillClose(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
    }
}
