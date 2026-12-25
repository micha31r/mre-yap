import SwiftUI


struct MainView: View {
    enum Page: String, CaseIterable, Identifiable {
        case general = "General"
        case instructions = "Instructions"
        case usage = "Usage"
        case account = "Account"

        var id: Self {
            self
        }

        var icon: String {
            switch self {
            case .general:
                "gearshape"
            case .instructions:
                "text.quote"
            case .usage:
                "chart.bar"
            case .account:
                "person.crop.circle"
            }
        }
    }

    let model: AppModel

    @State private var page: Page
    @State private var instructionsDraft: String?

    init(model: AppModel) {
        self.model = model
        _page = State(initialValue: model.session.isLoggedIn ? .general : .account)
    }

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { page in
                Label(page.rawValue, systemImage: page.icon)
            }
            .navigationSplitViewColumnWidth(180)
        } detail: {
            detail
                .formStyle(.grouped)
                .navigationTitle(page.rawValue)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch page {
        case .general:
            GeneralPage(model: model)
        case .instructions:
            InstructionsPage(
                session: model.session,
                preferences: model.preferences,
                draft: $instructionsDraft
            )
        case .usage:
            UsagePage(session: model.session)
        case .account:
            AccountPage(model: model)
        }
    }
}


struct ErrorText: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
        }
    }
}
