import AudioToolbox


/// The sounds of a dictation. As sounds of the system, they are off in silent mode.
enum Chime: String {
    case start = "Start"
    case done = "Done"
    case cancel = "Cancel"

    func play() {
        var sound: SystemSoundID = 0
        let file = Bundle.main.url(forResource: rawValue, withExtension: "wav")!
        AudioServicesCreateSystemSoundID(file as CFURL, &sound)
        AudioServicesPlaySystemSoundWithCompletion(sound) { @Sendable [sound] in
            AudioServicesDisposeSystemSoundID(sound)
        }
    }
}
