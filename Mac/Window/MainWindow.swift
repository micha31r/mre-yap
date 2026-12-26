import AppKit
import SwiftUI


/// The app's normal window. Yap is in the Dock only while this window is open.
final class MainWindow: NSObject, NSWindowDelegate {
    private let window = NSWindow()
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        window.title = "Yap"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true

        // An empty toolbar puts the window's buttons on a level with the top bar.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        super.init()
        window.setContentSize(CGSize(width: 960, height: 660))
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("Main")
        window.delegate = self
    }

    func open() {
        // SwiftUI draws the text that is added to a closed window upside down.
        if !window.isVisible && !window.isMiniaturized {
            showNewContent()
        }

        NSApplication.shared.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }

    private func showNewContent() {
        let frame = window.frame

        // The window takes its smallest size from the content.
        window.contentViewController = NSHostingController(
            rootView: MainView(model: model).frame(minWidth: 760, minHeight: 560)
        )
        window.setFrame(frame, display: false)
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
