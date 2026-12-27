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
        var hasMicrophone: () -> Bool = { AVAudioApplication.shared.recordPermission == .granted }
        var link = KeyboardLink()
        var isKeyboardOn: () -> Bool = { KeyboardLink().isKeyboardOn }
        var play: (Chime) -> Void = { $0.play() }

        // How long a message stays that needs no answer.
        var messageDuration = Duration.seconds(5)
    }

    private(set) var phase = Phase.idle
    private(set) var levels = LevelTrack()
    private(set) var startDate = Date.now

    // The keyboard started the latest dictation and gets its text.
    private(set) var isForKeyboard = false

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
    @ObservationIgnored private var workStart = ContinuousClock.now
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var messageEnd: Task<Void, Never>?
    @ObservationIgnored private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var keyboardStatus = KeyboardLink.Status(phase: .ready)

    private var isBusy: Bool {
        phase == .listening || phase == .working
    }

    private var isAllowed: Bool {
        session.isLoggedIn && preferences.allowsDataProcessing
    }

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
        system.link.observe(.statusWanted) { [weak self] in
            self?.answerKeyboard()
        }
        system.link.observe(.fullAccessMissing) { [weak self] in
            system.link.setFullAccess(false)
            self?.getReady()
        }
    }

    /// Keeps the microphone open for the keyboard, which can then start a dictation without
    /// opening the app. iOS only lets an app open it while the person sees the app.
    func getReady() {
        if isAllowed && system.isKeyboardOn() && system.hasMicrophone() {
            system.recorder.open()
        } else if !isBusy {
            system.recorder.close()
        }
    }

    /// Ends a dictation when the person withdraws the agreement. Yap also forgets it during a
    /// login, which keeps a failed dictation.
    func followAgreement() {
        if session.isLoggedIn && !preferences.allowsDataProcessing {
            cancel()
        } else {
            getReady()
        }
    }

    func start(forKeyboard: Bool = false) {
        if isBusy {
            return
        }

        if !isAllowed {
            closeMicrophone()
            return
        }

        let newDictation = Dictation(session: session, preferences: preferences)
        dictation = newDictation
        context = CorrectionContext()
        isForKeyboard = forKeyboard
        levels = LevelTrack()
        startDate = .now
        phase = .listening

        if forKeyboard {
            tellKeyboard(.listening(since: startDate))
        } else if !keyboardStatus.isText {
            keyboardStatus = KeyboardLink.Status(phase: .ready)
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
        if isBusy {
            record(.dictationCancelled)
        }

        if phase != .idle {
            system.play(.cancel)
        }

        system.recorder.stop()
        work?.cancel()
        dictation?.cancel()
        end(.idle)
    }

    func tryAgain() {
        guard case .failed(_, .tryAgain) = phase, let dictation, preferences.allowsDataProcessing else {
            return
        }

        showWorking()
        work = Task {
            await dictation.retryFailedPieces()
            await complete(dictation)
        }
    }

    func closeMicrophone() {
        system.recorder.close()
        system.link.clear()
    }

    /// Also removes a text that is still waiting for the keyboard.
    func discard() {
        cancel()
        closeMicrophone()
    }

    private func record(_ dictation: Dictation) async {
        if await !system.requestMicrophone() {
            record(.dictationFailed, problem: .noPermission)
            end(.failed("Yap needs the microphone.", .openSettings))
            return
        }

        if Task.isCancelled {
            return
        }

        var isRecording = false

        do {
            for try await event in system.recorder.start() {
                // The last event can still arrive after the dictation is cancelled.
                if Task.isCancelled {
                    return
                }

                switch event {
                case .levels(let newLevels):
                    levels.add(newLevels)

                    if !isRecording {
                        isRecording = true
                        system.play(.start)
                    }

                    if isForKeyboard {
                        tellKeyboard(.listening(since: startDate), levels: newLevels)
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
        workStart = .now
        system.play(.stop)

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
                record(.dictationFailed, problem: .noSpeech)
                end(.failed("No speech was heard.", nil))
                return
            }

            record(.dictationFinished, waitingSeconds: workStart.secondsAgo)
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

        record(.dictationFailed, problem: .init(error))
        end(.failed(error.localizedDescription, remedy))
    }

    private func record(
        _ name: AppEvent.Name,
        waitingSeconds: Double? = nil,
        problem: AppEvent.Problem? = nil
    ) {
        let source = isForKeyboard ? AppEvent.Source.keyboard : .button
        UsageStatistics(session: session, preferences: preferences)
            .record(AppEvent(name: name, source: source, waitingSeconds: waitingSeconds, problem: problem))
    }

    private func endBackgroundTask() {
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func end(_ newPhase: Phase, text: String? = nil) {
        phase = newPhase
        messageEnd?.cancel()

        if text != nil {
            system.play(.done)
        } else if case .failed = newPhase {
            system.play(.cancel)
        }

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

        getReady()
    }

    private func tellKeyboard(_ phase: KeyboardLink.Status.Phase, levels: [Float] = []) {
        keyboardStatus = KeyboardLink.Status(phase: phase, levels: levels)
        system.link.write(keyboardStatus)
    }

    /// Without an answer, the keyboard opens the app for the next dictation.
    private func answerKeyboard() {
        let canAnswer = isBusy ? isForKeyboard : system.recorder.isOpen

        if !canAnswer {
            return
        }

        if !keyboardStatus.isText {
            tellKeyboard(keyboardStatus.phase)
        } else if !keyboardStatus.isCurrent {
            tellKeyboard(.ready)
        }
    }
}
