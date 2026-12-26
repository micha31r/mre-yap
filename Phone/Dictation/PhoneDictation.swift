import AVFoundation
import Observation
import UIKit


/// Runs a dictation from the talk button, or from the keyboard, to the finished text.
@Observable
final class PhoneDictation {
    enum Phase: Equatable {
        case idle
        case listening
        case working
        case failed(String, Remedy?)
    }

    enum Remedy {
        case tryAgain
        case openSettings
    }

    /// What this class uses of the phone, which the tests replace.
    struct System {
        var recorder: any OpenRecorder = PhoneRecorder()
        var requestMicrophone: () async -> Bool = { await AVAudioApplication.requestRecordPermission() }
        var link = KeyboardLink()

        // How long a message stays that needs no answer.
        var messageDuration = Duration.seconds(5)
    }

    private(set) var phase = Phase.idle
    private(set) var levels = LevelBars.emptyLevels
    private(set) var startDate = Date.now

    // The keyboard started the latest dictation and gets its text.
    private(set) var isForKeyboard = false

    // While this is set, the keyboard can start a dictation without opening the app.
    private(set) var readyUntil: Date?

    // How long the microphone stays open after a dictation from the keyboard.
    private static let readyDuration: TimeInterval = 5 * 60

    // Ends a dictation that someone has walked away from.
    private static let longestDictation: TimeInterval = 20 * 60

    // People press the button while they finish the last word.
    private static let recordingTail = Duration.milliseconds(200)

    private let session: Session
    private let preferences: Preferences
    private let recentTexts: RecentTexts
    private let system: System

    @ObservationIgnored private var dictation: Dictation?
    @ObservationIgnored private var context = CorrectionContext()
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var readiness: Task<Void, Never>?
    @ObservationIgnored private var messageEnd: Task<Void, Never>?
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var keyboardStatus = KeyboardLink.Status(phase: .ready)

    init(session: Session, preferences: Preferences, recentTexts: RecentTexts, system: System = System()) {
        self.session = session
        self.preferences = preferences
        self.recentTexts = recentTexts
        self.system = system

        // Left over when the app was closed during a dictation.
        system.link.clear()

        system.link.observe(.start) { [weak self] in
            self?.start(forKeyboard: true)
        }
        system.link.observe(.finish) { [weak self] in
            self?.finish()
        }
        system.link.observe(.cancel) { [weak self] in
            self?.cancel()
        }
        system.link.observe(.tryAgain) { [weak self] in
            self?.tryAgain()
        }
        system.link.observe(.textReceived) { [weak self] in
            self?.tellKeyboard(.ready)
        }
    }

    func start(forKeyboard: Bool = false) {
        if phase == .listening || phase == .working {
            return
        }

        if !session.isLoggedIn {
            stopBeingReady()
            return
        }

        let newDictation = Dictation(session: session, vocabulary: preferences.vocabulary)
        dictation = newDictation
        context = CorrectionContext()
        isForKeyboard = forKeyboard
        levels = LevelBars.emptyLevels
        startDate = .now
        phase = .listening

        if forKeyboard {
            stayReady()
            tellKeyboard(.listening)
        }

        work = Task { await record(newDictation) }
    }

    func finish() {
        guard phase == .listening, let dictation else {
            return
        }

        Task {
            try? await Task.sleep(for: Self.recordingTail)

            // A cancelled dictation has already stopped the recorder.
            if self.dictation === dictation {
                system.recorder.stop()
            }
        }
    }

    func cancel() {
        system.recorder.stop()
        work?.cancel()
        dictation?.cancel()
        end(.idle)
    }

    func tryAgain() {
        guard case .failed(_, .tryAgain) = phase, let dictation else {
            return
        }

        showWorking()
        work = Task {
            await dictation.retryFailedPieces()
            await complete(dictation)
        }
    }

    /// Closes the microphone that waits for the keyboard.
    func stopBeingReady() {
        closeMicrophone()
        system.link.clear()
    }

    private func closeMicrophone() {
        readiness?.cancel()
        readyUntil = nil

        if phase != .listening {
            system.recorder.close()
        }
    }

    private func record(_ dictation: Dictation) async {
        if await !system.requestMicrophone() {
            end(.failed("Yap needs the microphone.", .openSettings))
            return
        }

        if Task.isCancelled {
            return
        }

        do {
            for try await event in system.recorder.start() {
                switch event {
                case .level(let level):
                    levels = levels.dropFirst() + [level]

                    if isForKeyboard {
                        tellKeyboard(.listening, level: level)
                    }

                    if startDate.timeIntervalSinceNow < -Self.longestDictation {
                        system.recorder.stop()
                    }
                case .piece(let audio):
                    dictation.add(audio)
                }
            }
        } catch {
            fail(error, remedy: nil)
            return
        }

        if !Task.isCancelled {
            showWorking()
            await complete(dictation)
        }
    }

    private func showWorking() {
        phase = .working

        if isForKeyboard {
            tellKeyboard(.working)
        }
    }

    private func complete(_ dictation: Dictation) async {
        // iOS stops an app soon after the person leaves it, and closes one that does not
        // end its task in time.
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackgroundTask()
        }

        defer {
            endBackgroundTask()
        }

        do {
            let transcripts = try await dictation.readTranscripts()

            if isForKeyboard, let newContext = system.link.takeContext() {
                context = newContext
            }

            let result = try await dictation.correct(
                transcripts,
                in: preferences.usesNearbyText ? context : CorrectionContext()
            )
            try Task.checkCancellation()

            guard let result else {
                end(.failed("No speech was heard.", nil))
                return
            }

            recentTexts.add(result)
            end(.idle, text: result.text)
        } catch {
            fail(error, remedy: .tryAgain)
        }
    }

    private func fail(_ error: Error, remedy: Remedy?) {
        if error is CancellationError || Task.isCancelled {
            return
        }

        end(.failed(error.localizedDescription, remedy))
    }

    private func endBackgroundTask() {
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func end(_ newPhase: Phase, text: String? = nil) {
        phase = newPhase
        messageEnd?.cancel()

        if case .failed(_, nil) = newPhase {
            messageEnd = Task {
                try? await Task.sleep(for: system.messageDuration)

                if !Task.isCancelled && phase == newPhase {
                    end(.idle)
                }
            }
        }

        if isForKeyboard {
            if case .failed(let message, let remedy) = newPhase {
                tellKeyboard(.failed(message, canTryAgain: remedy == .tryAgain))
            } else if let text {
                tellKeyboard(.text(text))
            } else {
                tellKeyboard(.ready)
            }
        }

        if readyUntil == nil {
            system.recorder.close()
        } else if isForKeyboard {
            readyUntil = .now + Self.readyDuration
        }
    }

    private func tellKeyboard(_ phase: KeyboardLink.Status.Phase, level: Float = 0) {
        if readyUntil != nil {
            keyboardStatus = KeyboardLink.Status(phase: phase, level: level)
            system.link.write(keyboardStatus)
        }
    }

    private func stayReady() {
        readyUntil = .now + Self.readyDuration
        readiness?.cancel()
        readiness = Task {
            while true {
                try? await Task.sleep(for: .seconds(1))

                if Task.isCancelled {
                    return
                }

                let isBusy = phase == .listening || phase == .working
                let isOver = !system.recorder.isOpen || (readyUntil ?? .distantPast) < .now

                if isOver && !isBusy {
                    closeMicrophone()

                    if !keyboardStatus.isText {
                        system.link.clear()
                    }

                    return
                }

                tellKeyboard(keyboardStatus.phase, level: keyboardStatus.level)
            }
        }
    }
}
