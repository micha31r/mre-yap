import AVFoundation
import ServiceManagement
import SwiftUI


struct SettingsPage: View {
    let model: AppModel

    @State private var microphones = Microphones.list()

    var body: some View {
        @Bindable var preferences = model.preferences

        PageColumn(title: "Settings") {
            VStack(spacing: 16) {
                HotkeyRow(model: model)
                Divider()
                SettingRow(title: "Microphone") {
                    MicrophoneMenu(microphones: microphones, selectedID: $preferences.microphoneID)
                }
                Divider()
                SettingRow(title: "Use nearby text", description: "Sends the app’s name and the text around the cursor.") {
                    Toggle("Use nearby text", isOn: $preferences.usesNearbyText)
                        .settingSwitch()
                }
                Divider()
                LoginItemRow()
            }
            .card()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasConnected)) { _ in
            microphones = Microphones.list()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasDisconnected)) { _ in
            microphones = Microphones.list()
        }
    }
}


struct SettingRow<Control: View>: View {
    let title: String
    var description: String?
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.medium)

                if let description {
                    Text(description)
                        .foregroundStyle(Color.faded)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            control
        }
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
