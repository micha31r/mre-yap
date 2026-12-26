import SwiftUI


struct KeyboardView: View {
    static let barHeight: CGFloat = 46

    let model: KeyboardModel

    var body: some View {
        ZStack(alignment: .top) {
            if isTyping {
                bar
                Keys(model: model)
                    .padding(.top, Self.barHeight)
            } else {
                dictation
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(Color.ink)
        .sensoryFeedback(.impact, trigger: model.status?.phase == .listening)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                model.dropOldStatus()
            }
        }
    }

    private var isTyping: Bool {
        switch model.status?.phase {
        case nil, .ready, .failed(_, canTryAgain: false):
            true
        case .listening, .working, .text, .failed(_, canTryAgain: true):
            false
        }
    }

    // Suggestions or a message, and the button to talk.
    private var bar: some View {
        HStack(spacing: 8) {
            Group {
                if let message {
                    Text(message)
                        .font(.callout)
                        .minimumScaleFactor(0.7)
                } else {
                    SuggestionRow(typing: model.typing)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            Button("Start recording", systemImage: "mic", action: model.talk)
                .buttonStyle(.pill(.brand, width: 56))
                .disabled(!model.hasFullAccess)
        }
        .modifier(BarLayout())
    }

    private var message: String? {
        if !model.hasFullAccess {
            return "Turn on Allow Full Access for Yap in Settings."
        }

        if case .failed(let message, _) = model.status?.phase {
            return message
        }

        return nil
    }

    @ViewBuilder
    private var dictation: some View {
        switch model.status?.phase {
        case .listening:
            LevelBars(levels: model.levels, height: 72)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .top) {
                    HStack {
                        Button("Cancel", systemImage: "xmark", action: model.cancel)
                            .buttonStyle(.pill(.key, width: 56))
                        Spacer()
                        Button("Stop", systemImage: "stop.fill", action: model.finish)
                            .buttonStyle(.pill(.stop, width: 56))
                    }
                    .modifier(BarLayout())
                }
        case .working:
            Orb(isMoving: true)
                .frame(width: 56)
                .accessibilityHidden(false)
                .accessibilityLabel("Writing")
        case .text(let text):
            VStack(spacing: 12) {
                Text(text)
                    .lineLimit(3)
                HStack {
                    Button("Dismiss", action: model.dismissText)
                        .buttonStyle(.pill(.key))
                    Button("Insert", action: model.insertText)
                        .buttonStyle(.pill(.brand))
                }
            }
            .padding(.horizontal, 20)
        case .failed(let message, canTryAgain: true):
            VStack(spacing: 12) {
                Text(message)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                HStack {
                    Button("Dismiss", action: model.cancel)
                        .buttonStyle(.pill(.key))
                    Button("Try again", action: model.tryAgain)
                        .buttonStyle(.pill(.brand))
                }
            }
            .padding(.horizontal, 20)
        case nil, .ready, .failed(_, canTryAgain: false):
            EmptyView()
        }
    }
}


/// Puts the buttons in the same corners while typing and while talking.
private struct BarLayout: ViewModifier {
    func body(content: Content) -> some View {
        content
            .labelStyle(.iconOnly)
            .controlSize(.small)
            .padding(.horizontal, 7)
            // Most apps have more space above the keyboard, but Safari has none.
            .padding(.top, 3)
            .frame(height: KeyboardView.barHeight, alignment: .top)
    }
}


private struct SuggestionRow: View {
    let typing: Typing

    var body: some View {
        HStack(spacing: 0) {
            ForEach(typing.suggestions, id: \.self) { suggestion in
                let isTypedWord = suggestion == typing.suggestions.first

                if !isTypedWord {
                    Divider()
                        .frame(height: 20)
                }

                Button(isTypedWord ? "“\(suggestion)”" : suggestion) {
                    typing.choose(suggestion)
                }
                .buttonStyle(.plain)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
            }
        }
    }
}
