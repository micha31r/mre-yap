import AVFoundation


nonisolated protocol AudioRecorder: Sendable {
    /// Records until `stop` is called, then ends the stream after the last piece.
    func start(microphoneID: String?) -> RecorderEvents

    func stop()
}


/// Records the microphone in pieces.
nonisolated final class Recorder: NSObject, AudioRecorder, @unchecked Sendable {
    // Starting and stopping happen on one queue and samples arrive on the other, so
    // stopping never waits for itself. Each queue owns the properties under it.
    private let sessionQueue = DispatchQueue(label: "Recorder.session", qos: .userInteractive)
    private var session: AVCaptureSession?

    private let sampleQueue = DispatchQueue(label: "Recorder.samples", qos: .userInteractive)
    private var reader: SampleReader?

    func start(microphoneID: String?) -> RecorderEvents {
        let (events, continuation) = RecorderEvents.makeStream()

        sessionQueue.async { [self] in
            // Runs after the last piece of the recording before this one.
            sampleQueue.async { [self] in
                reader = SampleReader(continuation: continuation)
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
                reader?.finish()
                reader = nil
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

        if status == kCMBlockBufferNoErr {
            reader?.add(samples)
        }
    }
}
