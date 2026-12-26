import SwiftUI


struct SettingsPage: View {
    let model: PhoneModel

    @Environment(\.dismiss) private var dismiss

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
                        NavigationLink("Names and terms") {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("One on each line.")
                                    .foregroundStyle(Color.faded)
                                VocabularyCard(preferences: preferences)
                            }
                            .settingPage("Names and terms")
                        }
                        Toggle("Use nearby text", isOn: $preferences.usesNearbyText)
                            .tint(.brand)
                    } footer: {
                        Text("The keyboard sends the text around the cursor.")
                            .foregroundStyle(Color.faded)
                    }

                    Section {
                        if let email = model.accountStatus.account?.email {
                            HStack(spacing: 12) {
                                AccountAvatar(email: email, size: 28)
                                Text(email)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                        }

                        Button("Log out", role: .destructive) {
                            dismiss()
                            Task { await model.logOut() }
                        }
                        .foregroundStyle(Color.danger)
                    } footer: {
                        Text("Your texts are deleted from this iPhone.")
                            .foregroundStyle(Color.faded)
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
