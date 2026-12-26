import AVFoundation


/// A recorder that keeps the microphone open between dictations until `close` is called.
/// It throws away what it hears between them.
nonisolated protocol OpenRecorder: Sendable {
    var isOpen: Bool { get }

    func open()

    /// Records until `stop` is called, then ends the stream after the last piece.
    func start() -> RecorderEvents

    func stop()

    func close()
}


nonisolated final class PhoneRecorder: OpenRecorder, @unchecked Sendable {
    // Owns everything below.
    private let queue = DispatchQueue(label: "PhoneRecorder", qos: .userInteractive)
    private var reader: SampleReader?

    // Nil while the microphone should be closed.
    private var engine: AVAudioEngine?
    private var isInterrupted = false

    init() {
        try? setCategory()
        let center = NotificationCenter.default

        // A phone call or another app has taken the microphone.
        center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt

            if type == AVAudioSession.InterruptionType.began.rawValue {
                self?.interrupt()
            } else {
                self?.resume()
            }
        }

        // The audio system of iOS has restarted, and the engine no longer works.
        center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.interrupt()
            self?.resume()
        }

        // The engine stops when headphones are connected or removed.
        center.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.reopen()
        }
    }

    var isOpen: Bool {
        queue.sync { engine?.isRunning ?? false }
    }

    func open() {
        queue.async { [self] in
            try? startEngine()
        }
    }

    func start() -> RecorderEvents {
        let (events, continuation) = RecorderEvents.makeStream()

        queue.async { [self] in
            reader = SampleReader(continuation: continuation)

            do {
                try startEngine()
            } catch {
                reader = nil
                continuation.finish(throwing: error)
            }
        }

        return events
    }

    func stop() {
        queue.async { [self] in
            reader?.finish()
            reader = nil
        }
    }

    func close() {
        queue.async { [self] in
            engine?.stop()
            engine = nil
            isInterrupted = false
        }

        // Lets the sound at the end of a dictation finish.
        queue.asyncAfter(deadline: .now() + 1) { [self] in
            if engine == nil {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    private func interrupt() {
        queue.async { [self] in
            reader?.finish()
            reader = nil
            isInterrupted = isInterrupted || engine != nil
            engine?.stop()
            engine = nil
        }
    }

    // iOS may refuse this in the background. The microphone then opens with the app.
    private func resume() {
        queue.async { [self] in
            if isInterrupted {
                try? startEngine()
            }
        }
    }

    private func reopen() {
        queue.async { [self] in
            if engine == nil {
                return
            }

            do {
                try startEngine()
            } catch {
                reader?.finish()
                reader = nil
            }
        }
    }

    private func setCategory() throws {
        try AVAudioSession.sharedInstance().setCategory(
            .playAndRecord,
            options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP]
        )
    }

    private func startEngine() throws {
        if engine?.isRunning == true {
            return
        }

        let audioSession = AVAudioSession.sharedInstance()
        try setCategory()
        try audioSession.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try audioSession.setActive(true)

        // An engine keeps the sample rate of the microphone that it started with.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)

        guard format.sampleRate > 0, let converter = SampleConverter(from: format) else {
            throw RecorderError.noMicrophone
        }

        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            self?.add(converter.convert(buffer))
        }
        try engine.start()
        self.engine = engine
        isInterrupted = false
    }

    private func add(_ samples: [Float]) {
        queue.async { [self] in
            reader?.add(samples)
        }
    }
}


/// Converts the microphone's samples to the ones that pieces are made of.
private nonisolated final class SampleConverter: @unchecked Sendable {
    private let converter: AVAudioConverter

    init?(from format: AVAudioFormat) {
        let pieceFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Double(PieceCutter.sampleRate),
            channels: 1,
            interleaved: false
        )

        guard let pieceFormat, let converter = AVAudioConverter(from: format, to: pieceFormat) else {
            return nil
        }

        self.converter = converter
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let ratio = converter.outputFormat.sampleRate / converter.inputFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16

        guard let output = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity) else {
            return []
        }

        var isRead = false
        converter.convert(to: output, error: nil) { _, status in
            status.pointee = isRead ? .noDataNow : .haveData
            isRead = true
            return buffer
        }

        guard let channel = output.floatChannelData?[0] else {
            return []
        }

        return Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
    }
}
