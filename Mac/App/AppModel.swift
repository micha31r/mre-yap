import AppKit
import Observation


/// Creates the parts of the app and connects them.
@Observable
final class AppModel {
    var page = Page.transcribe

    let preferences = Preferences()
    let permissions = Permissions()
    let recentTexts: RecentTexts
    let session: Session
    let accountStatus: AccountStatus
    let instructionsEditor: InstructionsEditor
    let controller: DictationController
    let hotkeyMonitor: HotkeyMonitor

    @ObservationIgnored private lazy var mainWindow = MainWindow(model: self)

    var agreement: DataAgreement {
        DataAgreement(session: session, preferences: preferences)
    }

    init() {
        let bundleID = Bundle.main.bundleIdentifier ?? "to.mre.yap"
        let folder = URL.applicationSupportDirectory.appending(path: bundleID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        recentTexts = RecentTexts(file: folder.appending(path: "texts.json"))

        let tokenStore = TokenStore(service: bundleID)
        session = Session(server: preferences.server, tokenStore: tokenStore)
        accountStatus = AccountStatus(session: session)
        instructionsEditor = InstructionsEditor(session: session)

        let controller = DictationController(
            session: session,
            preferences: preferences,
            recentTexts: recentTexts
        )
        self.controller = controller
        hotkeyMonitor = HotkeyMonitor(hotkey: preferences.hotkey) { action in
            controller.handle(action)
        }
    }

    func start() {
        NSApplication.shared.appearance = preferences.theme.appearance

        let widget = WidgetPanel(
            controller: controller,
            preferences: preferences,
            openWindow: { [weak self] in self?.openWindow() }
        )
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

        if !session.isLoggedIn || !preferences.allowsDataProcessing || !permissions.hasAll {
            openWindow()
        }

        Task { await followPermissions() }
    }

    func openWindow() {
        mainWindow.open()

        // The app is only in the Dock while the window is open.
        preferences.icon.apply()
    }

    func openSettings() {
        page = .settings
        openWindow()
    }

    func logOut() async {
        page = .transcribe
        controller.handle(.cancelled)
        recentTexts.deleteAll()
        await session.logOut()
    }

    func changeHotkey(to hotkey: Hotkey) {
        preferences.hotkey = hotkey
        hotkeyMonitor.updateTracker { $0.hotkey = hotkey }
    }

    func changeTheme(to theme: AppTheme) {
        preferences.theme = theme
        NSApplication.shared.appearance = theme.appearance
    }

    func changeIcon(to icon: AppIcon) {
        preferences.icon = icon
        icon.apply()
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
