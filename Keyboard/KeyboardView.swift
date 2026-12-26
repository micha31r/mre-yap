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
            case nil, .ready, .failed(_, canTryAgain: false):
                Button("Start recording", systemImage: "mic", action: model.talk)
                    .buttonStyle(.pill(.brand))
                    .controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .top) {
                        if case .failed(let message, _) = model.status?.phase {
                            Text(message)
                                .font(.callout)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .padding(.top, 16)
                                .padding(.horizontal, 12)
                        }
                    }
            case .listening:
                HStack(spacing: 0) {
                    Button("Cancel", action: model.cancel)
                        .buttonStyle(.pill(width: 112))
                    LevelBars(levels: model.levels, height: 28)
                        .foregroundStyle(Color.faded)
                        .frame(maxWidth: .infinity)
                    Button("Stop", systemImage: "stop.fill", action: model.finish)
                        .buttonStyle(.pill(.stop, width: 112))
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
            case .failed(let message, canTryAgain: true):
                VStack(spacing: 12) {
                    Text(message)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                    HStack {
                        Button("Dismiss", action: model.cancel)
                            .buttonStyle(.pill())
                        Button("Try again", action: model.tryAgain)
                            .buttonStyle(.pill(.brand))
                    }
                }
                .padding(.horizontal, 12)
            }
        }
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
