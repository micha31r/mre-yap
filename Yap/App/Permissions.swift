import AVFoundation
import AppKit
import Observation


@Observable
final class Permissions {
    private(set) var hasMicrophone = false
    private(set) var hasAccessibility = false

    var hasAll: Bool {
        hasMicrophone && hasAccessibility
    }

    init() {
        refresh()
    }

    func refresh() {
        let newMicrophone = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        let newAccessibility = AXIsProcessTrusted()

        if hasMicrophone != newMicrophone {
            hasMicrophone = newMicrophone
        }

        if hasAccessibility != newAccessibility {
            hasAccessibility = newAccessibility
        }
    }

    // macOS asks only once, so later clicks open System Settings instead.
    func requestMicrophone() async {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
        } else {
            openSettings("com.apple.preference.security?Privacy_Microphone")
        }

        refresh()
    }

    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openSettings("com.apple.preference.security?Privacy_Accessibility")
    }

    func openSettings(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
