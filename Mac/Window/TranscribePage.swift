import SwiftUI


/// The latest texts like a chat, with the newest one above the recording bar.
struct TranscribePage: View {
    let model: AppModel

    var body: some View {
        let texts = model.recentTexts.texts

        GeometryReader { page in
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if texts.isEmpty {
                            Text("Your texts appear here and stay on this Mac.")
                                .foregroundStyle(Color.faded)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }

                        ForEach(texts.reversed()) { text in
                            TextRow(text: text)
                        }

                        if !model.permissions.hasAll {
                            PermissionsCard(permissions: model.permissions)
                        }

                        if case .failed(let message, _) = model.controller.phase {
                            Text(message)
                        }
                    }
                    .pageColumn(bottomPadding: 0)
                    .frame(minHeight: page.size.height, alignment: .top)
                }
                .defaultScrollAnchor(.bottom)
                .onChange(of: texts.first?.id) { _, newestID in
                    scroller.scrollTo(newestID, anchor: .bottom)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            RecordingBar(model: model)
        }
        .topBar(title: "Transcribe")
    }
}


private struct RecordingBar: View {
    let model: AppModel

    @State private var isClearing = false
    @State private var isChoosingHotkey = false

    var body: some View {
        let controller = model.controller

        HStack(spacing: 12) {
            switch controller.phase {
            case .listening:
                cancelButton
                Spacer(minLength: 0)
                Button(action: controller.finish) {
                    HStack(spacing: 8) {
                        Image(systemName: "stop.fill")
                        Text("Stop")
                        Text(controller.startDate, style: .timer)
                            .monospacedDigit()
                    }
                }
                .buttonStyle(.pill(.stop))
            case .working:
                ProgressView()
                    .controlSize(.small)
                    .padding(.leading, 8)
                Text("Transcribing")
                    .fontWeight(.medium)
                Spacer(minLength: 0)
                cancelButton
            case .idle, .text, .failed:
                Button("Clear history", systemImage: "trash") {
                    isClearing = true
                }
                .buttonStyle(.pill(.quiet))
                .disabled(model.recentTexts.texts.isEmpty)

                if case .failed(_, .tryAgain) = controller.phase {
                    Button("Try again", systemImage: "arrow.clockwise", action: controller.tryAgain)
                        .buttonStyle(.pill())
                }

                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    if !isChoosingHotkey {
                        Text("Hold")
                    }

                    HotkeyButton(model: model, isChoosing: $isChoosingHotkey)

                    if !isChoosingHotkey {
                        Text("or")
                    }
                }
                .foregroundStyle(Color.faded)

                if !isChoosingHotkey {
                    Button("Start recording", systemImage: "mic", action: controller.startInWindow)
                        .buttonStyle(.pill(.brand))
                }
            }
        }
        .padding(8)
        .background(Color.card.shadow(.drop(color: .black.opacity(0.08), radius: 8, y: 2)), in: .capsule)
        .overlay(Capsule().strokeBorder(Color.line))
        .pageColumn(topPadding: 24, bottomPadding: 16)
        .background {
            LinearGradient(colors: [.page.opacity(0), .page], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.4))
        }
        .confirmationDialog("Clear history?", isPresented: $isClearing) {
            Button("Clear", role: .destructive, action: model.recentTexts.deleteAll)
        } message: {
            Text("Your texts will be deleted from this Mac.")
        }
    }

    private var cancelButton: some View {
        Button("Cancel", systemImage: "xmark", action: model.controller.cancel)
            .buttonStyle(.pill(.quiet))
    }
}


private struct TextRow: View {
    let text: RecentText

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text.text)
                .lineSpacing(3)
                .textSelection(.enabled)
            HStack {
                Text(text.summary)
                    .foregroundStyle(Color.faded)
                Spacer()
                CopyButton(text: text.text)
            }
        }
        .card()
    }
}


private struct PermissionsCard: View {
    let permissions: Permissions

    var body: some View {
        VStack(spacing: 16) {
            SettingRow(title: "Microphone", description: Text("To hear you while you talk.")) {
                PermissionButton(isAllowed: permissions.hasMicrophone) {
                    Task { await permissions.requestMicrophone() }
                }
            }
            Divider()
            SettingRow(title: "Accessibility", description: Text("To notice the hotkey and type into other apps.")) {
                PermissionButton(
                    isAllowed: permissions.hasAccessibility,
                    request: permissions.requestAccessibility
                )
            }
        }
        .card()
    }
}


private struct PermissionButton: View {
    let isAllowed: Bool
    let request: () -> Void

    var body: some View {
        if isAllowed {
            Label("Allowed", systemImage: "checkmark")
                .foregroundStyle(Color.faded)
                .frame(height: 32)
        } else {
            Button("Allow", action: request)
                .buttonStyle(.pill())
        }
    }
}
