import AVFoundation


/// The sounds of a dictation. They belong to the recording, so silent mode leaves them on.
enum Chime: String {
    case start = "Start"
    case stop = "Stop"
    case done = "Done"
    case cancel = "Cancel"

    // A player that nothing holds stops at once.
    private static var player: AVAudioPlayer?

    func play() {
        let file = Bundle.main.url(forResource: rawValue, withExtension: "wav")!
        Self.player = try? AVAudioPlayer(contentsOf: file)
        Self.player?.play()
    }
}
