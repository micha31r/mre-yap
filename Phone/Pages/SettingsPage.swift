import AuthenticationServices
import SwiftUI


struct SettingsPage: View {
    let model: PhoneModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.webAuthenticationSession) private var browser

    @State private var isWithdrawing = false
    @State private var vibrates = KeyboardLink().isVibrating

    var body: some View {
        @Bindable var preferences = model.preferences

        NavigationStack {
            List {
                Group {
                    Section {
                        NavigationLink("Keyboard") {
                            KeyboardPage()
                        }
                        NavigationLink("Instructions") {
                            VStack(alignment: .trailing, spacing: 12) {
                                InstructionsCard(editor: model.instructionsEditor)
                                InstructionsButtons(editor: model.instructionsEditor)
                            }
                            .task {
                                await model.instructionsEditor.load()
                            }
                            .settingPage("Instructions")
                        }
                        NavigationLink("Custom knowledge") {
                            KnowledgePage(preferences: preferences, sync: model.accountStatus.knowledgeSync)
                        }
                        Toggle("Vibrate when typing", isOn: $vibrates)
                            .tint(.brand)
                            .onChange(of: vibrates) {
                                KeyboardLink().setVibrating(vibrates)
                            }
                        Toggle("Use nearby text", isOn: $preferences.usesNearbyText)
                            .tint(.brand)
                    } footer: {
                        Text("The keyboard sends the text around the cursor.")
                            .foregroundStyle(Color.faded)
                    }

                    Section {
                        Picker("Theme", selection: $preferences.theme) {
                            ForEach(AppTheme.allCases, id: \.self) { theme in
                                Text(theme.rawValue.capitalized)
                            }
                        }
                    }

                    Section {
                        if let account = model.accountStatus.account {
                            Button {
                                Task { await openAccount() }
                            } label: {
                                HStack(spacing: 12) {
                                    AccountAvatar(email: account.email, size: 28)
                                    Text(account.maskedEmail)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(Color.faded)
                                }
                            }
                            .accessibilityHint("Manage account")
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                        }

                        Button("Log out", role: .destructive) {
                            dismiss()
                            Task { await model.logOut() }
                        }
                        .foregroundStyle(Color.danger)

                        Button("Delete account", role: .destructive) {
                            Task { await openAccount() }
                        }
                        .foregroundStyle(Color.danger)
                    }

                    Section {
                        Toggle("Share usage statistics", isOn: $preferences.sharesStatistics)
                            .tint(.brand)
                    } footer: {
                        Text(UsageStatistics.explanation)
                            .foregroundStyle(Color.faded)
                    }

                    Section {
                        Link("Help", destination: Preferences.website.appending(path: "support"))
                        Link("Privacy policy", destination: Preferences.website.appending(path: "privacy"))
                        Button("Stop data processing") {
                            isWithdrawing = true
                        }
                        .withdrawAlert(isPresented: $isWithdrawing, agreement: model.agreement)
                    }
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .background(Color.page)
            .navigationTitle("Settings")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                CloseButton {
                    dismiss()
                }
            }
        }
    }

    // The browser is still logged in from logging in to the app.
    private func openAccount() async {
        _ = try? await browser.authenticate(
            using: model.session.server.appending(path: "/v1/app_account"),
            callbackURLScheme: BrowserLogin.callbackScheme
        )
        await model.accountStatus.load()

        // The account was deleted there.
        if !model.session.isLoggedIn {
            dismiss()
            await model.logOut()
        }
    }
}


struct CloseButton: ToolbarContent {
    let close: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Close", systemImage: "xmark", action: close)
        }
    }
}


extension View {
    func settingPage(_ title: String) -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(Color.ink)
            .background(Color.page)
            .navigationTitle(title)
            .toolbarTitleDisplayMode(.inline)
    }
}
