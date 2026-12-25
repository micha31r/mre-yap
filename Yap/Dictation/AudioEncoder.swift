import AVFoundation


nonisolated enum AudioEncoder {
    enum EncodingError: Error {
        case noBuffer
    }

    /// Returns the samples as an M4A file that plays on its own.
    static func encode(_ samples: [Float]) throws -> Data {
        let url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appendingPathExtension("m4a")

        defer {
            try? FileManager.default.removeItem(at: url)
        }

        try write(samples, to: url)
        return try Data(contentsOf: url)
    }

    // AVAudioFile completes the file when it is released, at the end of this function.
    private static func write(_ samples: [Float], to url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: PieceCutter.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 32_000,
        ]
        let file = try AVAudioFile(forWriting: url, settings: settings)
        let frameCount = AVAudioFrameCount(samples.count)

        guard
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount),
            let channel = buffer.floatChannelData?[0]
        else {
            throw EncodingError.noBuffer
        }

        samples.withUnsafeBufferPointer { source in
            if let start = source.baseAddress {
                channel.update(from: start, count: source.count)
            }
        }

        buffer.frameLength = frameCount
        try file.write(from: buffer)
    }
}
