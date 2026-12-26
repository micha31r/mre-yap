import AVFoundation


/// The sounds of a dictation. An iPhone in silent mode plays them too, as a part of the
/// recording.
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
