import AVFoundation


nonisolated enum Microphones {
    static func list() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        ).devices
    }

    /// Returns the system's default microphone when the chosen one is not connected.
    static func find(id: String?) -> AVCaptureDevice? {
        if let id, let microphone = AVCaptureDevice(uniqueID: id) {
            return microphone
        }

        return AVCaptureDevice.default(for: .audio)
    }
}
