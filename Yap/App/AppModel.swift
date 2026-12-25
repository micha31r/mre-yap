import AppKit
import SwiftUI


/// Creates the parts of the app and connects them.
final class AppModel {
    let preferences: Preferences
    let permissions = Permissions()
    let recentTexts = RecentTexts()
    let session: Session
    let controller: DictationController
    let hotkeyMonitor: HotkeyMonitor

    private var widget: WidgetPanel?
    private lazy var mainWindow = MainWindow(model: self)

    init(preferences: Preferences = Preferences()) {
        self.preferences = preferences
        let tokenStore = TokenStore(service: Bundle.main.bundleIdentifier ?? "to.mre.yap")
        session = Session(server: preferences.server, tokenStore: tokenStore)

        let system = DictationController.System(hasMicrophone: { [permissions] in
            permissions.refresh()
            return permissions.hasMicrophone
        })
        let controller = DictationController(
            session: session,
            preferences: preferences,
            recentTexts: recentTexts,
            system: system
        )
        self.controller = controller
        hotkeyMonitor = HotkeyMonitor(hotkey: preferences.hotkey) { action in
            controller.handle(action)
        }
    }

    func start() {
        let widget = WidgetPanel(
            controller: controller,
            preferences: preferences,
            openWindow: { [weak self] in self?.openWindow() }
        )
        self.widget = widget
        widget.orderFrontRegardless()

        controller.onPhaseChange = { [hotkeyMonitor] phase in
            let isDictating = phase == .listening || phase == .working
            hotkeyMonitor.updateTracker { $0.isEscapeCaptured = isDictating }

            if phase == .listening {
                widget.moveToActiveScreen()
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                widget.moveToActiveScreen()
            }
        }

        if !session.isLoggedIn || !permissions.hasAll {
            openWindow()
        }

        Task { await followPermissions() }
    }

    func openWindow() {
        mainWindow.open()
    }

    func logIn() async throws {
        let login = BrowserLogin()
        let callback = try await mainWindow.openBrowser(at: login.makeURL(for: session.server))
        try await session.logIn(with: login, callback: callback)
    }

    func changeHotkey(to hotkey: Hotkey) {
        preferences.hotkey = hotkey
        hotkeyMonitor.updateTracker { $0.hotkey = hotkey }
    }

    func changeServer(to server: URL) {
        preferences.server = server
        session.changeServer(to: server)
    }

    // macOS does not tell an app when the person changes its permissions.
    private func followPermissions() async {
        while !Task.isCancelled {
            permissions.refresh()

            if permissions.hasAccessibility {
                hotkeyMonitor.start()
            } else if hotkeyMonitor.isRunning {
                hotkeyMonitor.stop()
            }

            try? await Task.sleep(for: .seconds(1))
        }
    }
}
