import SwiftUI


struct HomePage: View {
    let model: AppModel
    @Binding var page: Page

    var body: some View {
        PageColumn(title: "Home") {
            ErrorText(message: model.accountStatus.errorMessage)

            if !model.permissions.hasAll {
                PermissionsCard(permissions: model.permissions)
            }

            VStack(spacing: 16) {
                KeyCap(name: model.preferences.hotkey.name)
                Text("Hold to talk. Let go to type.")
                    .font(.title3.weight(.medium))
                Button("Change hotkey") {
                    page = .settings
                }
                .buttonStyle(.pill())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .card()

            PageHeader(title: "Recent")
                .padding(.top, 12)

            if model.recentTexts.texts.isEmpty {
                Text("Your texts appear here.")
                    .foregroundStyle(Color.faded)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .card()
            }

            ForEach(model.recentTexts.texts) { text in
                RecentTextRow(text: text)
            }
        }
    }
}


private struct KeyCap: View {
    let name: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        Text(name)
            .font(.title2.weight(.medium))
            .padding(.horizontal, 18)
            .frame(minWidth: 56, minHeight: 52)
            .background(Color.fill, in: shape)
            .overlay(shape.strokeBorder(Color.line))
    }
}


private struct RecentTextRow: View {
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
            SettingRow(title: "Microphone", description: "To hear you while you hold the hotkey.") {
                PermissionButton(isAllowed: permissions.hasMicrophone) {
                    Task { await permissions.requestMicrophone() }
                }
            }
            Divider()
            SettingRow(title: "Accessibility", description: "To notice the hotkey and type into other apps.") {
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
                .buttonStyle(.pill(.brand))
        }
    }
}
