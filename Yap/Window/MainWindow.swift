import AppKit
import AuthenticationServices
import SwiftUI


/// The app's normal window. Yap is in the Dock only while this window is open.
final class MainWindow: NSObject, NSWindowDelegate, ASWebAuthenticationPresentationContextProviding {
    private let window: NSWindow
    private var browserSession: ASWebAuthenticationSession?

    init(model: AppModel) {
        let content = NSHostingController(rootView: MainView(model: model))
        window = NSWindow(contentViewController: content)
        window.title = "Yap"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.setContentSize(CGSize(width: 760, height: 540))
        window.contentMinSize = CGSize(width: 640, height: 440)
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

    /// Returns the address that the browser opens to come back to the app.
    func openBrowser(at url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            // Sendable, because the system may call it on any thread.
            let browserSession = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: BrowserLogin.callbackScheme
            ) { @Sendable callback, error in
                continuation.resume(with: Result {
                    guard let callback else {
                        throw error ?? CancellationError()
                    }

                    return callback
                })
            }
            browserSession.presentationContextProvider = self
            browserSession.start()
            self.browserSession = browserSession
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window
    }

    func windowWillClose(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
    }
}
