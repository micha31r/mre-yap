import SwiftUI


struct WidgetView: View {
    let controller: DictationController
    let preferences: Preferences
    let openWindow: () -> Void

    @State private var isHovered = false

    var body: some View {
        content
            .foregroundStyle(.white)
            .background(.black.opacity(0.88), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.22)))
            .contentShape(shape)
            .onHover { isHovered = $0 }
            .padding(4)
            .environment(\.colorScheme, .dark)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
    }

    @ViewBuilder
    private var content: some View {
        switch controller.phase {
        case .idle:
            IdleView(hotkeyName: preferences.hotkey.name, isExpanded: isHovered, openWindow: openWindow)
        case .listening:
            Button(action: controller.finish) {
                LevelBars(levels: controller.levels)
            }
            .buttonStyle(.plain)
            .help("Finish")
            .accessibilityLabel("Listening. Finish")
        case .working:
            ProgressView()
                .controlSize(.small)
                .frame(width: 72, height: 32)
                .accessibilityLabel("Transcribing")
        case .text(let text, let note):
            TextCard(text: text, note: note, copy: controller.copy, dismiss: controller.dismiss)
                .id(text)
        case .failed(let message, let remedy):
            FailureCard(
                message: message,
                remedy: remedy,
                tryAgain: controller.tryAgain,
                openWindow: openWindow,
                dismiss: controller.dismiss
            )
        }
    }
}


private struct IdleView: View {
    let hotkeyName: String
    let isExpanded: Bool
    let openWindow: () -> Void

    var body: some View {
        Button(action: openWindow) {
            if isExpanded {
                Text("Hold \(hotkeyName) to speak")
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
            } else {
                Color.clear
                    .frame(width: 44, height: 10)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open Yap")
    }
}


private struct LevelBars: View {
    let levels: [Float]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(levels.indices, id: \.self) { index in
                Capsule()
                    .frame(width: 3, height: 3 + CGFloat(levels[index]) * 17)
            }
        }
        .frame(width: 96, height: 32)
        .contentShape(Rectangle())
        .animation(.linear(duration: 0.08), value: levels)
    }
}


private struct TextCard: View {
    let text: String
    let note: DictationController.TextNote
    let copy: (String) -> Void
    let dismiss: () -> Void

    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeader(message: message, dismiss: dismiss)
            Text(text)
                .font(.body)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
            CardButton(title: isCopied ? "Copied" : "Copy") {
                copy(text)
                isCopied = true
            }
        }
        .padding(14)
        .frame(width: 320)
        .task(id: isCopied) {
            if !isCopied {
                return
            }

            try? await Task.sleep(for: .seconds(1))

            if !Task.isCancelled {
                dismiss()
            }
        }
    }

    private var message: String {
        switch note {
        case .noTextBox:
            "Ready to copy"
        case .mayBePasted:
            "Pasted. Copy it if it is missing."
        case .pastedUncorrected:
            "Pasted without corrections"
        case .uncorrected:
            "Ready to copy, without corrections"
        }
    }
}


private struct FailureCard: View {
    let message: String
    let remedy: DictationController.Remedy?
    let tryAgain: () -> Void
    let openWindow: () -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeader(message: message, dismiss: dismiss)

            switch remedy {
            case .tryAgain:
                CardButton(title: "Try again", action: tryAgain)
            case .openWindow:
                CardButton(title: "Open Yap") {
                    dismiss()
                    openWindow()
                }
            case nil:
                EmptyView()
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}


private struct CardHeader: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(message)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
    }
}


private struct CardButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.white.opacity(0.18), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
