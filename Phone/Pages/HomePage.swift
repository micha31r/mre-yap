import SwiftUI


struct HomePage: View {
    let model: PhoneModel

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hidesKeyboardInvitation") private var hidesKeyboardInvitation = false
    @State private var isShowingSettings = false
    @State private var isShowingUsage = false
    @State private var isShowingKeyboard = false
    @State private var isKeyboardOn = KeyboardLink().isKeyboardOn

    var body: some View {
        NavigationStack {
            List {
                Group {
                    ErrorText(message: model.accountStatus.errorMessage)

                    if !hidesKeyboardInvitation && !isKeyboardOn {
                        KeyboardInvitation {
                            isShowingKeyboard = true
                        } hide: {
                            hidesKeyboardInvitation = true
                        }
                    }

                    // SwiftUI can draw an animation outside the main thread.
                    ForEach(model.recentTexts.texts) { @Sendable [model] text in
                        TextCard(text: text) {
                            model.recentTexts.delete(text)
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
                .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            // With half of the margin here and half in the rows, the buttons of a swiped card
            // are as far from the screen's edge as from the card.
            .contentMargins(.horizontal, 8, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .animation(.snappy, value: model.recentTexts.texts)
            .overlay {
                if model.recentTexts.texts.isEmpty {
                    VStack(spacing: 24) {
                        Orb(isMoving: true)
                            .frame(width: 96)
                        Text("Your texts appear here and stay on this iPhone.")
                            .foregroundStyle(Color.faded)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 240)
                    }
                }
            }
            .background(Color.page)
            .safeAreaInset(edge: .bottom) {
                TalkBar(dictation: model.dictation, recentTexts: model.recentTexts)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "person") {
                        isShowingSettings = true
                    }
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Orb()
                            .frame(width: 22)
                        Text("Yap")
                            .font(.headline)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingUsage = true
                    } label: {
                        UsageRing(usage: model.accountStatus.usage)
                            .frame(width: 22, height: 22)
                    }
                    .accessibilityLabel("Usage")
                }
            }
            .toolbarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsPage(model: model)
        }
        .sheet(isPresented: $isShowingUsage) {
            UsagePage(accountStatus: model.accountStatus)
        }
        .sheet(isPresented: $isShowingKeyboard) {
            NavigationStack {
                KeyboardPage()
                    .toolbar {
                        CloseButton {
                            isShowingKeyboard = false
                        }
                    }
            }
        }
        .fullScreenCover(isPresented: .constant(isReturningToKeyboard)) {
            ReturnPage(dictation: model.dictation)
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                isKeyboardOn = KeyboardLink().isKeyboardOn
            }
        }
        .onChange(of: isKeyboardOn, initial: true) {
            if isKeyboardOn {
                model.statistics.countKeyboard()
            }
        }
        .onChange(of: isShowingKeyboard || isShowingSettings) {
            // The person may have turned the keyboard on.
            isKeyboardOn = KeyboardLink().isKeyboardOn
            model.dictation.getReady()
        }
        .onChange(of: isReturningToKeyboard) {
            // An open sheet hides the page above. When Yap is already active, the person is
            // trying the keyboard in that sheet.
            if isReturningToKeyboard && scenePhase != .active {
                isShowingSettings = false
                isShowingUsage = false
                isShowingKeyboard = false
            }
        }
    }

    private var isReturningToKeyboard: Bool {
        model.dictation.isForKeyboard && model.dictation.phase == .listening
    }
}


private struct KeyboardInvitation: View {
    let open: () -> Void
    let hide: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "keyboard")
                .foregroundStyle(Color.faded)
            Text("Talk in any app")
                .fontWeight(.medium)
            Spacer(minLength: 0)
            Button("Set up", action: open)
                .buttonStyle(.pill())
            Button("Hide", systemImage: "xmark", action: hide)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(Color.faded)
                .frame(width: 28, height: 44)
        }
        .card(padding: 12)
    }
}


private nonisolated struct TextCard: View {
    let text: RecentText
    let delete: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text.text)
                .lineSpacing(3)
                .textSelection(.enabled)
            HStack(spacing: 8) {
                Text(text.summary)
                    .font(.footnote)
                    .foregroundStyle(Color.faded)
                Spacer(minLength: 0)
                CopyButton(text: text.text)
            }
        }
        .card()
        // Swiping all the way does the first action.
        .swipeActions(edge: .leading) {
            Button("Copy", systemImage: "square.on.square") {
                UIPasteboard.general.string = text.text
            }
            .tint(.gray)
            ShareLink(item: text.text)
                .tint(.blue)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive, action: delete)
                .tint(.red)
        }
    }
}
