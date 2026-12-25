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
            if model.session.isLoggedIn {
                HStack(spacing: 0) {
                    Sidebar(model: model)
                    openPage
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.page)
                }
            } else {
                LoginView(session: model.session, preferences: model.preferences)
                    .background(Color.page)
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
            Task { await model.accountStatus.load() }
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
    var description: String?
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: title, description: description)
                content
            }
            .pageColumn()
        }
    }
}


extension View {
    // From the top, the title is level with the logo in the sidebar.
    func pageColumn(topPadding: CGFloat = 32, bottomPadding: CGFloat = 32) -> some View {
        self
            .frame(maxWidth: 672, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.top, topPadding)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity)
    }
}


struct PageHeader: View {
    let title: String
    var description: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.title2.weight(.semibold))
                .frame(minHeight: 32)
                .accessibilityAddTraits(.isHeader)

            if let description {
                Text(description)
                    .foregroundStyle(Color.faded)
            }
        }
    }
}
