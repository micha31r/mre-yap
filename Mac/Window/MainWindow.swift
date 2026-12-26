import AppKit
import SwiftUI


/// The app's normal window. Yap is in the Dock only while this window is open.
final class MainWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow

    init(model: AppModel) {
        // The window takes its smallest size from the content.
        let content = NSHostingController(rootView: MainView(model: model).frame(minWidth: 760, minHeight: 560))
        window = NSWindow(contentViewController: content)
        window.title = "Yap"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true

        // An empty toolbar puts the window's buttons on a level with the top bar.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.setContentSize(CGSize(width: 960, height: 660))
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

    // In full screen, the empty toolbar would cover the top bar.
    func window(
        _ window: NSWindow,
        willUseFullScreenPresentationOptions proposedOptions: NSApplication.PresentationOptions
    ) -> NSApplication.PresentationOptions {
        proposedOptions.union(.autoHideToolbar)
    }

    func windowWillClose(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
    }
}
