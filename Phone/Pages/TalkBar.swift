import SwiftUI


/// The button that starts a dictation, which turns into its controls.
struct TalkBar: View {
    let dictation: PhoneDictation

    @Environment(\.openURL) private var openURL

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
                talkButton
            case .listening:
                ListeningBar(dictation: dictation)
            case .working:
                HStack(spacing: 12) {
                    Orb(isMoving: true)
                        .frame(width: 28)
                    Text("Writing…")
                        .fontWeight(.medium)
                    Spacer()
                    CircleButton(title: "Cancel", icon: "xmark", action: dictation.cancel)
                }
                .padding(.leading, 16)
                .bar()
            case .failed(let message, let remedy):
                VStack(spacing: 16) {
                    ErrorText(message: message)
                    remedyButton(remedy)
                }
                .padding(.vertical, 8)
                .card()
                talkButton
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

    private var talkButton: some View {
        CircleButton(title: "Talk", icon: "mic.fill", isMain: true, size: 80) {
            dictation.start()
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
        HStack(spacing: 12) {
            CircleButton(title: "Cancel", icon: "xmark", action: dictation.cancel)
            Spacer(minLength: 0)
            LevelBars(levels: dictation.levels, height: 32)
                .foregroundStyle(Color.brand)
            Text(dictation.startDate, style: .timer)
                .monospacedDigit()
                .foregroundStyle(Color.faded)
                .frame(width: 52, alignment: .leading)
            Spacer(minLength: 0)
            CircleButton(title: "Done", icon: "checkmark", isMain: true, action: dictation.finish)
        }
        .bar()
    }
}


private extension View {
    func bar() -> some View {
        self
            .padding(10)
            .frame(height: 80)
            .background(Color.card, in: .capsule)
            .overlay(Capsule().strokeBorder(Color.line))
    }
}
