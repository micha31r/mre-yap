import SwiftUI


enum Page {
    case home
    case instructions
    case usage
    case settings
}


struct MainView: View {
    let model: AppModel

    @State private var page = Page.home

    var body: some View {
        Group {
            if model.session.isLoggedIn {
                HStack(spacing: 0) {
                    Sidebar(model: model, page: $page)
                    Color.line
                        .frame(width: 1)
                    openPage
                }
            } else {
                LoginView(session: model.session, preferences: model.preferences)
            }
        }
        .foregroundStyle(Color.ink)
        .background(Color.page)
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
        switch page {
        case .home:
            HomePage(model: model, page: $page)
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
            .frame(maxWidth: 540, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.vertical, 48)
            .frame(maxWidth: .infinity)
        }
    }
}


struct PageHeader: View {
    let title: String
    var description: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            if let description {
                Text(description)
                    .foregroundStyle(Color.faded)
            }
        }
    }
}
