import SwiftUI


/// The bar that starts a dictation, and turns into its controls.
struct TalkBar: View {
    let dictation: PhoneDictation
    let recentTexts: RecentTexts

    @Environment(\.openURL) private var openURL
    @State private var isClearing = false

    var body: some View {
        VStack(spacing: 12) {
            switch dictation.phase {
            case .idle:
                if dictation.readyUntil != nil {
                    Note(text: "Ready for the keyboard") {
                        Button("Stop", action: dictation.stopBeingReady)
                    }
                }

                startBar
            case .listening:
                ListeningBar(dictation: dictation)
            case .working:
                HStack(spacing: 12) {
                    Orb(isMoving: true)
                        .frame(width: 24)
                        .padding(.leading, 12)
                    Text("Transcribing")
                        .fontWeight(.medium)
                    Spacer(minLength: 0)
                    Button("Cancel", action: dictation.cancel)
                        .buttonStyle(.pill(.quiet))
                }
                .bar()
            case .failed(let message, let remedy):
                Note(text: message) {
                    switch remedy {
                    case .tryAgain:
                        Button("Try again", action: dictation.tryAgain)
                    case .openSettings:
                        Button("Open Settings") {
                            openURL(URL(string: UIApplication.openSettingsURLString)!)
                        }
                    case nil:
                        EmptyView()
                    }
                }
                startBar
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background {
            VStack(spacing: 0) {
                LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                Color.page
            }
            .ignoresSafeArea()
        }
        .animation(.snappy, value: dictation.phase)
        .sensoryFeedback(.impact, trigger: dictation.phase == .listening)
    }

    private var startBar: some View {
        HStack(spacing: 0) {
            Button("Clear", systemImage: "trash") {
                isClearing = true
            }
            .buttonStyle(.pill(.quiet))
            .accessibilityLabel("Clear history")
            .disabled(recentTexts.texts.isEmpty)
            .confirmationDialog("Clear history?", isPresented: $isClearing) {
                Button("Clear", role: .destructive, action: recentTexts.deleteAll)
            } message: {
                Text("Your texts will be deleted from this iPhone.")
            }
            Spacer(minLength: 0)
            Button("Start recording", systemImage: "mic") {
                dictation.start()
            }
            .buttonStyle(.pill(.brand))
        }
        .bar()
        .onDisappear {
            isClearing = false
        }
    }
}


/// A line above the bar, which leaves the bar where it is.
private struct Note<Action: View>: View {
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 12) {
            Text(text)
            action
                .fontWeight(.semibold)
                .fixedSize()
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.card, in: .rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.line))
    }
}


struct ListeningBar: View {
    let dictation: PhoneDictation

    // The same for both buttons, which keeps the level bars in the middle.
    private let buttonWidth: CGFloat = 112

    var body: some View {
        HStack(spacing: 0) {
            Button("Cancel", action: dictation.cancel)
                .buttonStyle(.pill(width: buttonWidth))
            LevelBars(levels: dictation.levels)
                .foregroundStyle(Color.faded)
                .frame(maxWidth: .infinity)
            Button(action: dictation.finish) {
                HStack(spacing: 8) {
                    Image(systemName: "stop.fill")
                    Text(dictation.startDate, style: .timer)
                        .monospacedDigit()
                }
            }
            .buttonStyle(.pill(.stop, width: buttonWidth))
            .accessibilityLabel("Stop")
        }
        .bar()
    }
}


private extension View {
    func bar() -> some View {
        self
            .padding(8)
            .background(Color.card.shadow(.drop(color: .black.opacity(0.08), radius: 8, y: 2)), in: .capsule)
            .overlay(Capsule().strokeBorder(Color.line))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
