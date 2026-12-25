import SwiftUI


/// The bar that starts a dictation, and turns into its controls.
struct TalkBar: View {
    let dictation: PhoneDictation
    let recentTexts: RecentTexts

    @Environment(\.openURL) private var openURL
    @State private var isClearing = false

    var body: some View {
        VStack(spacing: 12) {
            if dictation.readyUntil != nil && dictation.phase != .listening && dictation.phase != .working {
                HStack(spacing: 12) {
                    Text("Ready for the keyboard")
                        .foregroundStyle(Color.faded)
                    Button("Stop", action: dictation.stopBeingReady)
                        .fontWeight(.medium)
                }
                .font(.footnote)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(Color.card, in: .capsule)
                .overlay(Capsule().strokeBorder(Color.line))
            }

            switch dictation.phase {
            case .idle:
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
                VStack(spacing: 16) {
                    ErrorText(message: message)
                    remedyButton(remedy)
                }
                .padding(.vertical, 8)
                .card()
                startBar
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.3))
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

    @ViewBuilder
    private func remedyButton(_ remedy: PhoneDictation.Remedy?) -> some View {
        switch remedy {
        case .tryAgain:
            Button("Try again", action: dictation.tryAgain)
                .buttonStyle(.pill())
        case .openSettings:
            Button("Open Settings") {
                openURL(URL(string: UIApplication.openSettingsURLString)!)
            }
            .buttonStyle(.pill())
        case nil:
            EmptyView()
        }
    }
}


struct ListeningBar: View {
    let dictation: PhoneDictation

    var body: some View {
        HStack(spacing: 0) {
            Button("Cancel", action: dictation.cancel)
                .buttonStyle(.pill(.quiet))
                .fixedSize()
            LevelBars(levels: dictation.levels)
                .foregroundStyle(Color.faded)
                .frame(maxWidth: .infinity)
            Button(action: dictation.finish) {
                HStack(spacing: 8) {
                    Image(systemName: "stop.fill")
                    Text("Stop")
                    Text(dictation.startDate, style: .timer)
                        .monospacedDigit()
                }
            }
            .buttonStyle(.pill(.stop))
            .fixedSize()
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
