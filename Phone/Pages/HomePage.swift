import SwiftUI


struct HomePage: View {
    let model: PhoneModel

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hidesKeyboardInvitation") private var hidesKeyboardInvitation = false
    @State private var isShowingSettings = false
    @State private var isShowingKeyboard = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ErrorText(message: model.accountStatus.errorMessage)

                    if !hidesKeyboardInvitation && !KeyboardLink().hasKeyboard {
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
                .padding(16)
                .animation(.snappy, value: model.recentTexts.texts)
            }
            .overlay {
                if model.recentTexts.texts.isEmpty {
                    VStack(spacing: 24) {
                        Orb(isMoving: true)
                            .frame(width: 96)
                        Text(model.dictation.phase == .idle ? "Tap to talk" : " ")
                            .font(.title2.weight(.semibold))
                    }
                }
            }
            .background(Color.page)
            .safeAreaInset(edge: .bottom) {
                TalkBar(dictation: model.dictation)
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Orb()
                            .frame(width: 22)
                        Text("Yap")
                            .font(.headline)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "person") {
                        isShowingSettings = true
                    }
                    .tint(.ink)
                }
            }
            .toolbarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsPage(model: model)
        }
        .sheet(isPresented: $isShowingKeyboard) {
            NavigationStack {
                KeyboardPage()
            }
        }
        .fullScreenCover(isPresented: .constant(isReturningToKeyboard)) {
            ReturnPage(dictation: model.dictation)
        }
        .onChange(of: isReturningToKeyboard) {
            // An open sheet hides the page above. When Yap is already active, the person is
            // trying the keyboard in that sheet.
            if isReturningToKeyboard && scenePhase != .active {
                isShowingSettings = false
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
                Menu {
                    ShareLink(item: text.text)
                    Button("Delete", systemImage: "trash", role: .destructive, action: delete)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .foregroundStyle(Color.faded)
                .accessibilityLabel("More")
                CopyButton(text: text.text)
            }
        }
        .card()
    }
}
