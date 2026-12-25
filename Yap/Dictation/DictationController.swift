import AppKit
import Observation


/// Runs a dictation from pressing the hotkey to placing the text.
@Observable
final class DictationController {
    enum Phase: Equatable {
        case idle
        case listening
        case working
        case text(String, TextNote)
        case failed(String, Remedy?)
    }

    enum TextNote {
        case noTextBox

        // Pasted, but the app did not say whether a text box had the focus.
        case mayBePasted

        case pastedUncorrected
        case uncorrected
    }

    enum Remedy {
        case tryAgain
        case openWindow
    }

    /// What the controller uses of the Mac, which the tests replace.
    struct System {
        var recorder: any AudioRecorder = Recorder()
        var hasMicrophone: () -> Bool
        var findFocus: () async -> FocusedElement? = FocusedElement.find
        var paste: (String) async -> Void = Paster.paste
    }

    private(set) var phase = Phase.idle {
        didSet {
            onPhaseChange(phase)
        }
    }

    // The latest loudness of the voice, oldest first.
    private(set) var levels = emptyLevels

    @ObservationIgnored var onPhaseChange: (Phase) -> Void = { _ in }

    private static let emptyLevels = [Float](repeating: 0, count: 12)

    // A shorter press is a slip.
    private static let shortestPress = Duration.milliseconds(300)

    // Another key this soon after the hotkey means a shortcut.
    private static let shortcutWindow = Duration.milliseconds(500)

    // People let go of the key while they finish the last word.
    private static let recordingTail = Duration.milliseconds(200)

    private static let noteDuration = Duration.seconds(6)

    @ObservationIgnored private let session: Session
    @ObservationIgnored private let preferences: Preferences
    @ObservationIgnored private let recentTexts: RecentTexts
    @ObservationIgnored private let system: System

    @ObservationIgnored private var dictation: Dictation?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var dismissal: Task<Void, Never>?

    init(session: Session, preferences: Preferences, recentTexts: RecentTexts, system: System) {
        self.session = session
        self.preferences = preferences
        self.recentTexts = recentTexts
        self.system = system
    }

    func handle(_ action: HotkeyTracker.Action) {
        switch action {
        case .pressed:
            start()
        case .released:
            finish()
        case .cancelled:
            cancel()
        case .interrupted:
            if let dictation, dictation.startTime.duration(to: .now) < Self.shortcutWindow {
                cancel()
            }
        }
    }

    func finish() {
        guard phase == .listening, let dictation, dictation.focus == nil else {
            return
        }

        if dictation.startTime.duration(to: .now) < Self.shortestPress {
            cancel()
            return
        }

        dictation.focus = Task { await system.findFocus() }

        Task {
            try? await Task.sleep(for: Self.recordingTail)

            // A cancelled dictation has already stopped the system.recorder.
            if self.dictation === dictation {
                system.recorder.stop()
            }
        }
    }

    func tryAgain() {
        guard case .failed(_, .tryAgain) = phase, let dictation else {
            return
        }

        dismissal?.cancel()
        phase = .working
        work = Task {
            await dictation.retryFailedPieces(transcribe: transcribe)
            await complete(dictation)
        }
    }

    func copy(_ text: String) {
        Paster.copy(text)
    }

    func dismiss() {
        dismissal?.cancel()
        dictation = nil
        phase = .idle
    }

    private func start() {
        if phase == .listening || phase == .working {
            NSSound.beep()
            return
        }

        dismissal?.cancel()

        if !session.isLoggedIn {
            phase = .failed(ServiceError.loggedOut.localizedDescription, .openWindow)
            return
        }

        if !system.hasMicrophone() {
            phase = .failed("Yap needs the microphone.", .openWindow)
            return
        }

        let newDictation = Dictation()
        dictation = newDictation
        levels = Self.emptyLevels
        phase = .listening
        work = Task { await record(newDictation) }

        // Wakes the server while the person speaks, so the first piece does not wait.
        Task { try? await session.request { try await $0.loadUsage() } }
    }

    private func cancel() {
        guard phase == .listening || phase == .working else {
            return
        }

        system.recorder.stop()
        work?.cancel()
        dictation?.cancel()
        dismiss()
    }

    private func record(_ dictation: Dictation) async {
        do {
            for try await event in system.recorder.start(microphoneID: preferences.microphoneID) {
                switch event {
                case .level(let level):
                    levels = levels.dropFirst() + [level]
                case .piece(let audio):
                    dictation.add(audio, transcribe: transcribe)
                }
            }
        } catch {
            if !Task.isCancelled {
                fail(error.localizedDescription, remedy: nil)
            }

            return
        }

        if Task.isCancelled {
            return
        }

        phase = .working
        await complete(dictation)
    }

    private func transcribe(_ audio: Data) async throws -> String {
        let vocabulary = preferences.vocabulary
        return try await session.request { service in
            try await service.transcribe(audio, vocabulary: vocabulary)
        }
    }

    private func complete(_ dictation: Dictation) async {
        do {
            let transcripts = try await dictation.readTranscripts().filter { !$0.isEmpty }

            if transcripts.isEmpty {
                fail("No speech was heard.", remedy: nil)
                return
            }

            let focus = await dictation.focus?.value
            let surroundings = await focus?.readSurroundings() ?? FocusedElement.Surroundings()
            let correctedText = try await correct(transcripts, focus: focus, surroundings: surroundings)
            try Task.checkCancellation()

            // The transcripts still hold what was said when the correction fails.
            let text = correctedText ?? transcripts.joined(separator: " ")

            if text.isEmpty {
                fail("No speech was heard.", remedy: nil)
                return
            }

            await place(text, focus: focus, surroundings: surroundings, isCorrected: correctedText != nil)
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled {
                return
            }

            fail(error.localizedDescription, remedy: .tryAgain)
        }
    }

    /// Returns nil when the service cannot correct the transcripts.
    private func correct(
        _ transcripts: [String],
        focus: FocusedElement?,
        surroundings: FocusedElement.Surroundings
    ) async throws -> String? {
        var context = CorrectionContext(vocabulary: preferences.vocabulary)

        if preferences.usesNearbyText, let focus {
            context = CorrectionContext(
                appName: focus.appName,
                surroundings: surroundings,
                vocabulary: preferences.vocabulary
            )
        }

        do {
            return try await session.request { [context] service in
                try await service.correct(transcripts, context: context)
            }
        } catch is ServiceError {
            return nil
        }
    }

    private func place(
        _ text: String,
        focus: FocusedElement?,
        surroundings: FocusedElement.Surroundings,
        isCorrected: Bool
    ) async {
        recentTexts.add(text)
        let currentFocus = await system.findFocus()

        // The person may cancel, or move to another text box, before the text is ready.
        if Task.isCancelled {
            return
        }

        guard let focus, let currentFocus, focus.kind != .other, currentFocus.isSame(as: focus) else {
            dictation = nil
            phase = .text(text, isCorrected ? .noTextBox : .uncorrected)
            return
        }

        let spacedText = TextSpacing.addSpaces(
            to: text,
            before: surroundings.textBefore,
            after: surroundings.textAfter
        )
        dictation = nil

        if !isCorrected {
            showBriefly(.text(text, .pastedUncorrected))
        } else if focus.kind == .unknown {
            showBriefly(.text(text, .mayBePasted))
        } else {
            phase = .idle
        }

        await system.paste(spacedText)
    }

    private func fail(_ message: String, remedy: Remedy?) {
        if remedy == .tryAgain {
            phase = .failed(message, remedy)
            return
        }

        dictation = nil
        showBriefly(.failed(message, remedy))
    }

    private func showBriefly(_ newPhase: Phase) {
        dismissal?.cancel()
        phase = newPhase
        dismissal = Task {
            try? await Task.sleep(for: Self.noteDuration)

            if !Task.isCancelled && phase == newPhase {
                dismiss()
            }
        }
    }
}
