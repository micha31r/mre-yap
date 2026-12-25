import SwiftUI


struct KeyboardView: View {
    let model: KeyboardModel

    var body: some View {
        VStack(spacing: 8) {
            main
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 6) {
                if model.needsGlobe {
                    KeyButton(title: "Next keyboard", icon: "globe", action: model.switchKeyboard)
                }

                KeyButton(title: ".") {
                    model.type(".")
                }
                KeyButton(title: "space", isWide: true) {
                    model.type(" ")
                }
                KeyButton(title: "Return", icon: "return") {
                    model.type("\n")
                }
                KeyButton(title: "Delete", icon: "delete.left", action: model.deleteBackward)
                    .buttonRepeatBehavior(.enabled)
            }
        }
        .padding(8)
        .foregroundStyle(Color.ink)
        .sensoryFeedback(.impact, trigger: model.status?.phase == .listening)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                model.dropOldStatus()
            }
        }
    }

    @ViewBuilder
    private var main: some View {
        if !model.hasFullAccess {
            Text("Turn on Allow Full Access for Yap in Settings.")
                .foregroundStyle(Color.faded)
                .multilineTextAlignment(.center)
        } else {
            switch model.status?.phase {
            case nil, .ready:
                TalkButton(action: model.talk)
            case .listening:
                HStack {
                    Button("Cancel", action: model.cancel)
                        .buttonStyle(.pill(.quiet))
                    LevelBars(levels: model.levels, height: 28)
                        .foregroundStyle(Color.faded)
                        .frame(maxWidth: .infinity)
                    Button("Stop", systemImage: "stop.fill", action: model.finish)
                        .buttonStyle(.pill(.stop))
                }
                .padding(.horizontal, 12)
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
                            .buttonStyle(.pill())
                        Button("Insert", action: model.insertText)
                            .buttonStyle(.pill(.brand))
                    }
                }
                .padding(.horizontal, 12)
            case .failed(let message, let canTryAgain):
                VStack(spacing: 12) {
                    ErrorText(message: message)

                    if canTryAgain {
                        HStack {
                            Button("Dismiss", action: model.cancel)
                                .buttonStyle(.pill())
                            Button("Try again", action: model.tryAgain)
                                .buttonStyle(.pill(.brand))
                        }
                    } else {
                        TalkButton(action: model.talk)
                    }
                }
            }
        }
    }
}


private struct TalkButton: View {
    let action: () -> Void

    var body: some View {
        Button("Start recording", systemImage: "mic", action: action)
            .buttonStyle(.pill(.brand))
            .controlSize(.large)
    }
}


private struct KeyButton: View {
    let title: String
    var icon: String?
    var isWide = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let icon {
                    Image(systemName: icon)
                } else {
                    Text(title)
                }
            }
            .frame(maxWidth: isWide ? .infinity : 56)
            .frame(height: 46)
            .background(Color.key, in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
