import AVFoundation
import ServiceManagement
import SwiftUI


struct SettingsPage: View {
    let model: AppModel

    @State private var microphones = Microphones.list()
    @State private var isWithdrawing = false

    var body: some View {
        @Bindable var preferences = model.preferences

        PageColumn(title: "Settings") {
            SettingsSection(title: "Dictation") {
                HotkeyRow(model: model)
                Divider()
                SettingRow(title: "Microphone") {
                    MicrophoneMenu(microphones: microphones, selectedID: $preferences.microphoneID)
                }
                Divider()
                SettingRow(
                    title: "Use nearby text",
                    description: Text("Sends the app’s name and the text around the cursor.")
                ) {
                    Toggle("Use nearby text", isOn: $preferences.usesNearbyText)
                        .settingSwitch()
                }
            }
            SettingsSection(title: "Appearance") {
                SettingRow(title: "Theme") {
                    ThemePicker(model: model)
                }
                Divider()
                SettingRow(title: "Icon") {
                    IconPicker(model: model)
                }
            }
            SettingsSection(title: "General") {
                LoginItemRow()
                Divider()
                LinkRow(title: "Help", page: "support")
                Divider()
                LinkRow(title: "Privacy policy", page: "privacy")
                Divider()
                SettingRow(title: "Data processing") {
                    Button("Stop") {
                        isWithdrawing = true
                    }
                    .buttonStyle(.pill(.danger))
                    .withdrawAlert(isPresented: $isWithdrawing, agreement: model.agreement)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasConnected)) { _ in
            microphones = Microphones.list()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasDisconnected)) { _ in
            microphones = Microphones.list()
        }
    }
}


private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 16) {
                content
            }
            .card()
        }
        .padding(.top, 8)
    }
}


struct SettingRow<Control: View>: View {
    let title: String
    var description: Text?
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.medium)

                if let description {
                    description
                        .foregroundStyle(Color.faded)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            control
        }
    }
}


/// Opens a page of the website.
private struct LinkRow: View {
    let title: String
    let page: String

    var body: some View {
        Link(destination: Preferences.website.appending(path: page)) {
            SettingRow(title: title) {
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(Color.faded)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}


private struct MicrophoneMenu: View {
    let microphones: [AVCaptureDevice]
    @Binding var selectedID: String?

    var body: some View {
        Menu(selectedName) {
            Picker("Microphone", selection: $selectedID) {
                Text("System default").tag(String?.none)

                ForEach(microphones, id: \.uniqueID) { microphone in
                    Text(microphone.localizedName).tag(String?.some(microphone.uniqueID))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        .menuStyle(.button)
        .buttonStyle(.pill())
        .fixedSize()
        .accessibilityLabel("Microphone, \(selectedName)")
    }

    private var selectedName: String {
        if selectedID == nil {
            return "System default"
        }

        return microphones.first { $0.uniqueID == selectedID }?.localizedName ?? "Not connected"
    }
}


private struct ThemePicker: View {
    let model: AppModel

    var body: some View {
        Picker("Theme", selection: Binding(get: { model.preferences.theme }, set: model.changeTheme)) {
            ForEach(AppTheme.allCases, id: \.self) { theme in
                Text(theme.rawValue.capitalized)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }
}


private struct LoginItemRow: View {
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var errorMessage: String?

    var body: some View {
        SettingRow(title: "Open at login") {
            Toggle("Open at login", isOn: $opensAtLogin)
                .settingSwitch()
                .onChange(of: opensAtLogin, changeLoginItem)
        }
        ErrorText(message: errorMessage)
    }

    private func changeLoginItem() {
        let isEnabled = SMAppService.mainApp.status == .enabled

        if opensAtLogin == isEnabled {
            return
        }

        do {
            if opensAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }

            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            opensAtLogin = isEnabled
        }
    }
}


private extension Toggle {
    func settingSwitch() -> some View {
        labelsHidden()
            .toggleStyle(.switch)
    }
}
