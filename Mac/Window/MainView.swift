import SwiftUI


enum Page {
    case transcribe
    case instructions
    case usage
    case settings
}


struct MainView: View {
    let model: AppModel

    var body: some View {
        Group {
            if !model.session.isLoggedIn {
                LoginView(
                    session: model.session,
                    preferences: model.preferences,
                    personalData: model.personalData
                )
                .background(Color.page)
            } else if !model.preferences.allowsDataProcessing {
                AgreementPage(agreement: model.agreement, logOut: model.logOut)
                    .background(Color.page)
            } else {
                HStack(spacing: 0) {
                    Sidebar(model: model)
                    openPage
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.page)
                }
            }
        }
        .foregroundStyle(Color.ink)
        .tint(.brand)
        .ignoresSafeArea()
        .task(id: model.session.token) {
            await model.instructionsEditor.load()
            await model.accountStatus.load()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task {
                try? await model.agreement.load()
                await model.accountStatus.load()
            }
        }
    }

    @ViewBuilder
    private var openPage: some View {
        switch model.page {
        case .transcribe:
            TranscribePage(model: model)
        case .instructions:
            InstructionsPage(editor: model.instructionsEditor, preferences: model.preferences)
        case .usage:
            UsagePage(accountStatus: model.accountStatus)
        case .settings:
            SettingsPage(model: model)
        }
    }
}


/// A page as one narrow column.
struct PageColumn<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content
            }
            .pageColumn()
        }
        .topBar(title: title)
    }
}


extension View {
    func pageColumn(topPadding: CGFloat = 24, bottomPadding: CGFloat = 32) -> some View {
        self
            .frame(maxWidth: 672, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.top, topPadding)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
    }

    /// Puts the page's title and buttons above it, on a level with the window's own buttons.
    func topBar(title: String, @ViewBuilder buttons: () -> some View = { EmptyView() }) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.title3.weight(.medium))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                buttons()
                    .fixedSize()
            }
            .padding(.horizontal, 16)
            .frame(height: topBarHeight)
            Color.line
                .frame(height: 1)
            self
                .clipped()
        }
    }
}


/// The window's own buttons are in the middle of this height.
let topBarHeight: CGFloat = 52
