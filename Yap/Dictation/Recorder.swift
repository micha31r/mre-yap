import AVFoundation


nonisolated enum RecorderEvent: Sendable {
    // How loud the voice is, from 0 to 1.
    case level(Float)

    case piece(Data)
}


nonisolated protocol AudioRecorder: Sendable {
    typealias Events = AsyncThrowingStream<RecorderEvent, Error>

    /// Records until `stop` is called, then ends the stream after the last piece.
    func start(microphoneID: String?) -> Events

    func stop()
}


/// Records the microphone in pieces.
nonisolated final class Recorder: NSObject, AudioRecorder, @unchecked Sendable {
    enum RecorderError: LocalizedError {
        case noMicrophone
        case microphoneFailed

        var errorDescription: String? {
            switch self {
            case .noMicrophone:
                "No microphone was found."
            case .microphoneFailed:
                "The microphone could not be started."
            }
        }
    }

    // Starting and stopping happen on one queue and samples arrive on the other, so
    // stopping never waits for itself. Each queue owns the properties under it.
    private let sessionQueue = DispatchQueue(label: "Recorder.session", qos: .userInteractive)
    private var session: AVCaptureSession?

    private let sampleQueue = DispatchQueue(label: "Recorder.samples", qos: .userInteractive)
    private var cutter = PieceCutter()
    private var continuation: Events.Continuation?

    func start(microphoneID: String?) -> Events {
        let (events, continuation) = Events.makeStream()

        sessionQueue.async { [self] in
            // Runs after the last piece of the recording before this one.
            sampleQueue.async { [self] in
                cutter = PieceCutter()
                self.continuation = continuation
            }

            do {
                let newSession = try makeSession(microphoneID: microphoneID)
                newSession.startRunning()

                if !newSession.isRunning {
                    throw RecorderError.microphoneFailed
                }

                session = newSession
            } catch {
                continuation.finish(throwing: error)
            }
        }

        return events
    }

    func stop() {
        sessionQueue.async { [self] in
            session?.stopRunning()
            session = nil

            // Runs after the samples that are already on this queue.
            sampleQueue.async { [self] in
                if let lastPiece = cutter.finish() {
                    send(lastPiece)
                }

                continuation?.finish()
                continuation = nil
            }
        }
    }

    private func makeSession(microphoneID: String?) throws -> AVCaptureSession {
        guard let microphone = Microphones.find(id: microphoneID) else {
            throw RecorderError.noMicrophone
        }

        let input = try AVCaptureDeviceInput(device: microphone)
        let output = AVCaptureAudioDataOutput()
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: PieceCutter.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        output.setSampleBufferDelegate(self, queue: sampleQueue)

        let newSession = AVCaptureSession()

        guard newSession.canAddInput(input), newSession.canAddOutput(output) else {
            throw RecorderError.microphoneFailed
        }

        newSession.addInput(input)
        newSession.addOutput(output)
        return newSession
    }

    private func send(_ piece: [Float]) {
        do {
            let audio = try AudioEncoder.encode(piece)
            continuation?.yield(.piece(audio))
        } catch {
            continuation?.finish(throwing: error)
        }
    }
}


extension Recorder: AVCaptureAudioDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let blockBuffer = sampleBuffer.dataBuffer else {
            return
        }

        let sampleCount = blockBuffer.dataLength / MemoryLayout<Float>.size
        var samples = [Float](repeating: 0, count: sampleCount)

        let status = samples.withUnsafeMutableBytes { bytes in
            CMBlockBufferCopyDataBytes(
                blockBuffer,
                atOffset: 0,
                dataLength: bytes.count,
                destination: bytes.baseAddress!
            )
        }

        if sampleCount == 0 || status != kCMBlockBufferNoErr {
            return
        }

        continuation?.yield(.level(measureLevel(samples)))

        if let piece = cutter.add(samples) {
            send(piece)
        }
    }

    // Speech is mostly between -50 and -10 decibels.
    private nonisolated func measureLevel(_ samples: [Float]) -> Float {
        let meanSquare = samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)
        let decibels = 10 * log10(max(meanSquare, 1e-10))
        return min(max((decibels + 50) / 40, 0), 1)
    }
}
