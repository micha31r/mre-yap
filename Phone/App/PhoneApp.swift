import SwiftUI


@main
struct PhoneApp: App {
    @State private var model = PhoneModel()

    var body: some Scene {
        WindowGroup {
            MainView(model: model)
        }
    }
}


/// Creates the parts of the app and connects them.
final class PhoneModel {
    let preferences: Preferences
    let session: Session
    let accountStatus: AccountStatus
    let instructionsEditor: InstructionsEditor
    let recentTexts: RecentTexts
    let personalData: PersonalData
    let dictation: PhoneDictation

    init() {
        preferences = Preferences()
        session = Session(server: preferences.server, tokenStore: TokenStore(service: "to.mre.yap"))
        instructionsEditor = InstructionsEditor(session: session)
        recentTexts = RecentTexts(file: URL.documentsDirectory.appending(path: "texts.json"))
        dictation = PhoneDictation(session: session, preferences: preferences, recentTexts: recentTexts)
        personalData = PersonalData(
            preferences: preferences,
            recentTexts: recentTexts,
            discardDictation: dictation.discard
        )
        accountStatus = AccountStatus(session: session, personalData: personalData)
    }

    var agreement: DataAgreement {
        DataAgreement(session: session, preferences: preferences)
    }

    func logOut() async {
        personalData.delete()
        await session.logOut()
    }
}


private struct MainView: View {
    let model: PhoneModel

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !model.session.isLoggedIn {
                LoginView(
                    session: model.session,
                    preferences: model.preferences,
                    personalData: model.personalData
                )
            } else if !model.preferences.allowsDataProcessing {
                AgreementPage(agreement: model.agreement, logOut: model.logOut)
            } else {
                HomePage(model: model)
            }
        }
        .foregroundStyle(Color.ink)
        .background(Color.page)
        .tint(.ink)
        .onOpenURL { url in
            if url == KeyboardLink.dictationURL {
                model.dictation.start(forKeyboard: true)
            }
        }
        .onChange(of: model.preferences.allowsDataProcessing) {
            model.dictation.getReady()
        }
        .task(id: model.session.token) {
            model.dictation.getReady()
            await model.instructionsEditor.load()
            await model.accountStatus.load()
        }
        .onChange(of: model.preferences.theme, initial: true) {
            showTheme()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                model.dictation.getReady()
                Task {
                    try? await model.agreement.load()
                    await model.accountStatus.load()
                }
            }
        }
    }

    // On the window, so that an open sheet follows too.
    private func showTheme() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = model.preferences.theme.interfaceStyle
            }
        }
    }
}
