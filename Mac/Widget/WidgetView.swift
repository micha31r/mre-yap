import SwiftUI


struct WidgetView: View {
    let controller: DictationController
    let preferences: Preferences
    let openWindow: () -> Void

    @State private var isHovered = false

    var body: some View {
        content
            .foregroundStyle(Color.ink)
            .background(Color.page.shadow(.inner(color: .white.opacity(0.14), radius: 1, y: 1.5)), in: shape)
            .overlay(shape.strokeBorder(Color.line))
            .contentShape(shape)
            .onHover { isHovered = $0 }
            .padding(4)
            .environment(\.colorScheme, .dark)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 16, style: .circular)
    }

    @ViewBuilder
    private var content: some View {
        switch controller.phase {
        case .idle:
            IdleView(
                hotkeyName: preferences.hotkey.name,
                size: preferences.widgetSide.idleSize,
                isExpanded: isHovered,
                openWindow: openWindow
            )
        case .listening where controller.isHandsFree:
            HStack(spacing: 0) {
                IconButton(name: "Cancel", icon: "xmark", action: controller.cancel)
                LevelTrackBars(track: controller.levels)
                    .frame(width: 72)
                IconButton(name: "Finish", icon: "checkmark", action: controller.finish)
            }
        case .listening:
            Button(action: controller.finish) {
                LevelTrackBars(track: controller.levels)
                    .frame(width: 96, height: 32)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Finish")
            .accessibilityLabel("Listening. Finish")
        case .working:
            HStack(spacing: 0) {
                IconButton(name: "Cancel", icon: "xmark", action: controller.cancel)
                WaitingDots()
                    .padding(.trailing, 12)
            }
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
    let size: CGSize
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
                    .frame(width: size.width, height: size.height)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open Yap")
    }
}


private struct IconButton: View {
    let name: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 36, height: 32)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
    }
}


private struct WaitingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isFaded = false

    var body: some View {
        HStack(spacing: 4) {
            // SwiftUI can draw an animation outside the main thread.
            ForEach(LevelBars.emptyLevels.indices, id: \.self) { @Sendable [isFaded] index in
                Circle()
                    .frame(width: 2)
                    .opacity(isFaded ? 0.25 : 1)
                    .animation(.easeInOut(duration: 0.5).repeatForever().delay(Double(index) * 0.06), value: isFaded)
            }
        }
        .onAppear { isFaded = !reducesMotion }
        .accessibilityElement()
        .accessibilityLabel("Transcribing")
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
