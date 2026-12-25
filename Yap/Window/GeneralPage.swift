import AVFoundation
import ServiceManagement
import SwiftUI


struct GeneralPage: View {
    let model: AppModel

    @State private var microphones = Microphones.list()
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        @Bindable var preferences = model.preferences

        Form {
            if !model.permissions.hasAll {
                PermissionsSection(permissions: model.permissions)
            }

            Section {
                HotkeyRow(model: model)
            } footer: {
                if model.preferences.hotkey == .fn {
                    Text("If fn also opens something else, set “Press 🌐 key to” to “Do Nothing” in Keyboard settings.")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Picker("Microphone", selection: $preferences.microphoneID) {
                    Text("System default").tag(String?.none)

                    ForEach(microphones, id: \.uniqueID) { microphone in
                        Text(microphone.localizedName).tag(String?.some(microphone.uniqueID))
                    }

                    if let id = preferences.microphoneID, !microphones.contains(where: { $0.uniqueID == id }) {
                        Text("Not connected").tag(String?.some(id))
                    }
                }

                Toggle(isOn: $preferences.usesNearbyText) {
                    Text("Use nearby text")
                    Text("Sends the app’s name and the text around the cursor, for better spelling and tone.")
                }
            }

            Section {
                Toggle("Open at login", isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin, changeLoginItem)
                ErrorText(message: loginItemError)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasConnected)) { _ in
            microphones = Microphones.list()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVCaptureDeviceWasDisconnected)) { _ in
            microphones = Microphones.list()
        }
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

            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            opensAtLogin = isEnabled
        }
    }
}


private struct PermissionsSection: View {
    let permissions: Permissions

    var body: some View {
        Section("Permissions") {
            PermissionRow(
                title: "Microphone",
                reason: "Hears you while you hold the hotkey.",
                isAllowed: permissions.hasMicrophone
            ) {
                Task { await permissions.requestMicrophone() }
            }
            PermissionRow(
                title: "Accessibility",
                reason: "Notices the hotkey and types into other apps.",
                isAllowed: permissions.hasAccessibility,
                request: permissions.requestAccessibility
            )
        }
    }
}


private struct PermissionRow: View {
    let title: String
    let reason: String
    let isAllowed: Bool
    let request: () -> Void

    var body: some View {
        LabeledContent {
            if isAllowed {
                Label("Allowed", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Allow…", action: request)
            }
        } label: {
            Text(title)
            Text(reason)
        }
    }
}
