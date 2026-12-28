import SwiftUI


struct KeyboardView: View {
    static let barHeight: CGFloat = 61
    static let buttonHeight: CGFloat = 48
    static let resultsHeight: CGFloat = 48

    let model: KeyboardModel

    var body: some View {
        ZStack(alignment: .top) {
            if isTyping {
                VStack(spacing: 0) {
                    bar

                    if model.emoji.query != nil {
                        EmojiResults(model: model)
                            .frame(height: Self.resultsHeight)
                    }

                    if model.typing.keySet == .emoji && model.emoji.query == nil {
                        EmojiBoard(model: model)
                    } else {
                        Keys(model: model)
                    }
                }
            } else {
                dictation
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // In the middle of what people see as the keyboard, which goes on below the keys.
                    .padding(.top, Self.barHeight)
                dictationBar
            }
        }
        .foregroundStyle(Color.ink)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.impact, trigger: isRecording)
        .task {
            while !Task.isCancelled {
                model.checkApp()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var isRecording: Bool {
        if case .listening = model.status?.phase {
            return true
        }

        return false
    }

    private var isTyping: Bool {
        switch model.status?.phase {
        case nil, .ready, .failed(_, canTryAgain: false):
            true
        case .listening, .working, .text, .failed(_, canTryAgain: true):
            false
        }
    }

    // Suggestions, a message or the search for emoji, and the button to talk.
    private var bar: some View {
        HStack(spacing: 8) {
            Group {
                if let query = model.emoji.query {
                    EmojiSearch(query: query)
                } else if model.typing.keySet == .emoji {
                    Button(action: model.emoji.startSearch) {
                        Label("Search emoji", systemImage: "magnifyingglass")
                            .labelStyle(.titleAndIcon)
                            .foregroundStyle(Color.faded)
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity, maxHeight: 44, alignment: .leading)
                            .background(Color.key.opacity(0.5), in: .capsule)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                } else if let message {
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
                .buttonStyle(.pill(.brand, width: Self.buttonHeight, height: Self.buttonHeight))
                .font(.title3)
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

    // The buttons for a recording, in the corners.
    @ViewBuilder
    private var dictationBar: some View {
        switch model.status?.phase {
        case .listening, .working:
            HStack {
                Button("Cancel", action: model.cancel)
                    .buttonStyle(.pill(.key, width: StopButton.width))
                Spacer()

                if case .listening(let startDate) = model.status?.phase {
                    StopButton(startDate: startDate, action: model.finish)
                }
            }
            .modifier(BarLayout())
        case nil, .ready, .text, .failed:
            EmptyView()
        }
    }

    @ViewBuilder
    private var dictation: some View {
        switch model.status?.phase {
        case .listening:
            DictationStep(name: "Recording") {
                LevelTrackBars(track: model.levels)
                    .foregroundStyle(Color.faded)
            }
        case .working:
            DictationStep(name: "Transcribing") {
                Orb(isMoving: true)
                    .frame(width: 40)
            }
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
            .frame(height: KeyboardView.buttonHeight)
            .padding(.horizontal, 7)
            // After a change from Apple's keyboard, iOS leaves another 17 points above this one.
            .padding(.top, 12)
            .frame(height: KeyboardView.barHeight, alignment: .top)
    }
}


/// What happens to a recording now.
private struct DictationStep<Picture: View>: View {
    let name: String
    @ViewBuilder let picture: Picture

    var body: some View {
        VStack(spacing: 8) {
            picture
                .frame(height: 40)
            Text(name)
                .fontWeight(.medium)
        }
    }
}


private struct SuggestionRow: View {
    let typing: Typing

    var body: some View {
        HStack(spacing: 0) {
            ForEach(typing.suggestions, id: \.self) { suggestion in
                if suggestion != typing.suggestions.first {
                    Divider()
                        .frame(height: 20)
                }

                Button {
                    typing.choose(suggestion)
                } label: {
                    Text(suggestion.kind == .typedWord ? "“\(suggestion.text)”" : suggestion.text)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(
                            suggestion.kind == .correction ? Color.key.opacity(0.7) : .clear,
                            in: .rect(cornerRadius: 10)
                        )
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}


private struct EmojiSearch: View {
    let query: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.faded)
            Text(query.isEmpty ? "Search emoji" : query)
                .foregroundStyle(query.isEmpty ? Color.faded : Color.ink)
                .truncationMode(.head)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: 44, alignment: .leading)
        .background(Color.key.opacity(0.5), in: .capsule)
    }
}


private struct EmojiResults: View {
    let model: KeyboardModel

    var body: some View {
        if model.emoji.hasNoResults {
            Text("No Results")
                .font(.callout)
                .foregroundStyle(Color.faded)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(model.emoji.results, id: \.text) { emoji in
                        Button(model.emoji.applyTone(to: emoji)) {
                            model.pick(emoji)
                        }
                        .font(.system(size: 30))
                        .frame(width: 46, height: 44)
                    }
                }
                .padding(.horizontal, 7)
            }
            .buttonStyle(.plain)
            .scrollIndicators(.hidden)
            .scrollEdgeEffectHidden()
        }
    }
}
