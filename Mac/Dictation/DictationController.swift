import AVFoundation
import AppKit
import Observation


/// Runs a dictation from pressing the hotkey to placing the text.
@Observable
final class DictationController {
    enum Phase: Equatable {
        case idle
        case listening
        case working
        case text(String, note: String)
        case failed(String, Remedy?)
    }

    enum Remedy {
        case tryAgain
        case openWindow
    }

    /// What the controller uses of the Mac, which the tests replace.
    struct System {
        var recorder: any AudioRecorder = Recorder()
        var hasMicrophone = { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }
        var findFocus: () async -> FocusedElement? = FocusedElement.find
        var paste: (String) async -> Void = Paster.paste
    }

    private(set) var phase = Phase.idle {
        didSet {
            onPhaseChange(phase)
        }
    }

    // The latest loudness of the voice, oldest first.
    private(set) var levels = LevelBars.emptyLevels

    private(set) var startDate = Date.now

    @ObservationIgnored var onPhaseChange: (Phase) -> Void = { _ in }

    // A shorter press is a slip.
    private static let shortestPress = Duration.milliseconds(300)

    // Another key this soon after the hotkey means a shortcut.
    private static let shortcutWindow = Duration.milliseconds(500)

    // People let go of the key while they finish the last word.
    private static let recordingTail = Duration.milliseconds(200)

    private static let noteDuration = Duration.seconds(6)

    private let session: Session
    private let preferences: Preferences
    private let recentTexts: RecentTexts
    private let system: System

    @ObservationIgnored private var dictation: Dictation?

    // The window shows the text itself, so it is not pasted anywhere.
    @ObservationIgnored private var isInWindow = false

    // Set when the person lets go of the hotkey.
    @ObservationIgnored private var focusSearch: Task<FocusedElement?, Never>?

    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var dismissal: Task<Void, Never>?

    init(session: Session, preferences: Preferences, recentTexts: RecentTexts, system: System = System()) {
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

    func startInWindow() {
        start(inWindow: true)
    }

    func finish() {
        guard phase == .listening, let dictation, focusSearch == nil else {
            return
        }

        if dictation.startTime.duration(to: .now) < Self.shortestPress {
            cancel()
            return
        }

        focusSearch = Task { await system.findFocus() }

        Task {
            try? await Task.sleep(for: Self.recordingTail)

            // A cancelled dictation has already stopped the recorder.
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
            await dictation.retryFailedPieces()
            await complete(dictation)
        }
    }

    func dismiss() {
        dismissal?.cancel()
        dictation = nil
        phase = .idle
    }

    private func start(inWindow: Bool = false) {
        if phase == .listening || phase == .working {
            NSSound.beep()
            return
        }

        dismissal?.cancel()

        if !session.isLoggedIn {
            phase = .failed(ServiceError.loggedOut.localizedDescription, .openWindow)
            return
        }

        if !preferences.allowsDataProcessing {
            phase = .failed("Allow data processing first.", .openWindow)
            return
        }

        if !system.hasMicrophone() {
            phase = .failed("Yap needs the microphone.", .openWindow)
            return
        }

        let newDictation = Dictation(session: session, preferences: preferences)
        dictation = newDictation
        isInWindow = inWindow
        focusSearch = nil
        startDate = .now
        levels = LevelBars.emptyLevels
        phase = .listening
        work = Task { await record(newDictation) }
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
                case .levels(let newLevels):
                    levels = Array((levels + newLevels).suffix(levels.count))
                case .piece(let audio):
                    dictation.add(audio)
                }
            }
        } catch {
            if !Task.isCancelled {
                fail(error.localizedDescription)
            }

            return
        }

        if Task.isCancelled {
            return
        }

        phase = .working
        await complete(dictation)
    }

    private func complete(_ dictation: Dictation) async {
        do {
            let transcripts = try await dictation.readTranscripts()
            let focus = await focusSearch?.value
            let context = await focus?.readContext() ?? CorrectionContext()
            let result = try await dictation.correct(
                transcripts,
                in: preferences.usesNearbyText ? context : CorrectionContext()
            )
            try Task.checkCancellation()

            guard let result else {
                fail("No speech was heard.")
                return
            }

            recentTexts.add(result)

            if isInWindow {
                dismiss()
            } else {
                await place(result, focus: focus, context: context)
            }
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled {
                return
            }

            phase = .failed(error.localizedDescription, .tryAgain)
        }
    }

    private func place(
        _ result: Dictation.Result,
        focus: FocusedElement?,
        context: CorrectionContext
    ) async {
        let text = result.text
        let currentFocus = await system.findFocus()

        // The person may cancel, or move to another text box, before the text is ready.
        if Task.isCancelled {
            return
        }

        guard let focus, let currentFocus, focus.kind != .other, currentFocus.isSame(as: focus) else {
            dictation = nil
            phase = .text(text, note: result.isCorrected ? "Ready to copy" : "Ready to copy, without corrections")
            return
        }

        let spacedText = TextSpacing.addSpaces(
            to: text,
            before: context.textBeforeCursor,
            after: context.textAfterCursor
        )
        dictation = nil

        if !result.isCorrected {
            showBriefly(.text(text, note: "Pasted without corrections"))
        } else if focus.kind == .unknown {
            showBriefly(.text(text, note: "Pasted. Copy it if it is missing."))
        } else {
            phase = .idle
        }

        await system.paste(spacedText)
    }

    private func fail(_ message: String) {
        dictation = nil
        showBriefly(.failed(message, nil))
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
