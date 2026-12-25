import SwiftUI


struct WidgetView: View {
    let controller: DictationController
    let preferences: Preferences
    let openWindow: () -> Void

    @State private var isHovered = false

    var body: some View {
        content
            .foregroundStyle(Color.ink)
            .background(Color.page.opacity(0.96), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.2)))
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
                    .foregroundStyle(Color.brand)
                    .frame(width: 96, height: 32)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Finish")
            .accessibilityLabel("Listening. Finish")
        case .working:
            Orb(isMoving: true)
                .frame(width: 20)
                .frame(width: 72, height: 32)
                .accessibilityHidden(false)
                .accessibilityLabel("Transcribing")
        case .text(let text, let note):
            TextCard(text: text, note: note, dismiss: controller.dismiss)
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


private struct TextCard: View {
    let text: String
    let note: String
    let dismiss: () -> Void

    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeader(message: note, dismiss: dismiss)
            Text(text)
                .font(.body)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(isCopied ? "Copied" : "Copy") {
                Paster.copy(text)
                isCopied = true
            }
            .buttonStyle(.pill(.brand))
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
                Button("Try again", action: tryAgain)
                    .buttonStyle(.pill(.brand))
            case .openWindow:
                Button("Open Yap") {
                    dismiss()
                    openWindow()
                }
                .buttonStyle(.pill(.brand))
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
                .foregroundStyle(Color.faded)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.bold())
                    .foregroundStyle(Color.faded)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
    }
}
