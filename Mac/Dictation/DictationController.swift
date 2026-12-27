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
        var play: (Chime) -> Void = { $0.play() }
    }

    private(set) var phase = Phase.idle {
        didSet {
            onPhaseChange(phase)
        }
    }

    // The latest loudness of the voice, oldest first.
    private(set) var levels = LevelTrack()

    private(set) var startDate = Date.now

    // It goes on until the person presses the hotkey again or uses a button.
    private(set) var isHandsFree = false

    @ObservationIgnored var onPhaseChange: (Phase) -> Void = { _ in }

    /// What a press of the hotkey is for.
    private enum Press {
        case talking
        case startingHandsFree
        case finishing
    }

    // A shorter press is a slip, or the first of two that start a hands-free dictation.
    private static let shortestPress = Duration.milliseconds(300)
    private static let secondPressWindow = Duration.milliseconds(400)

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

    // The microphone takes a moment to open. A dictation that ends before stays silent.
    @ObservationIgnored private var isMicrophoneOpen = false

    // The window shows the text itself, so it is not pasted anywhere.
    @ObservationIgnored private var isInWindow = false

    @ObservationIgnored private var press: Press?
    @ObservationIgnored private var pressTime = ContinuousClock.now

    // Waits for the second press, and cancels the dictation without one.
    @ObservationIgnored private var slip: Task<Void, Never>?

    // Set when the person finishes talking.
    @ObservationIgnored private var focusSearch: Task<FocusedElement?, Never>?

    @ObservationIgnored private var workStart = ContinuousClock.now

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
            pressHotkey()
        case .released:
            releaseHotkey()
        case .cancelled:
            cancel()
        case .interrupted:
            interruptPress()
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
            stop()
            return
        }

        slip?.cancel()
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
        showWorking()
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

    func cancel() {
        if phase == .listening || phase == .working {
            record(.dictationCancelled)
            stop()
        }
    }

    /// Also removes a text or a failed dictation that is still showing.
    func discard() {
        stop()
        dismiss()
    }

    /// Ends the dictation without a text, such as after a slip of the hotkey.
    private func stop() {
        guard phase == .listening || phase == .working else {
            return
        }

        if isMicrophoneOpen {
            system.play(.cancel)
        }

        slip?.cancel()
        system.recorder.stop()
        work?.cancel()
        dictation?.cancel()
        dismiss()
    }

    private func pressHotkey() {
        pressTime = .now

        guard phase == .listening, focusSearch == nil else {
            start()
            press = phase == .listening && focusSearch == nil ? .talking : nil
            return
        }

        if let slip {
            slip.cancel()
            self.slip = nil
            isHandsFree = true
            press = .startingHandsFree
        } else {
            press = .finishing
        }
    }

    private func releaseHotkey() {
        let endedPress = press
        press = nil

        guard phase == .listening else {
            return
        }

        switch endedPress {
        case .talking where pressTime.duration(to: .now) < Self.shortestPress:
            slip = Task {
                try? await Task.sleep(for: Self.secondPressWindow)

                if !Task.isCancelled {
                    stop()
                }
            }
        case .talking, .finishing:
            finish()
        case .startingHandsFree, nil:
            break
        }
    }

    /// Another key went down while the hotkey was held.
    private func interruptPress() {
        switch press {
        case .talking, .startingHandsFree:
            if pressTime.duration(to: .now) < Self.shortcutWindow {
                stop()
            }
        case .finishing:
            // A shortcut with the hotkey, such as fn+Delete, does not end a hands-free dictation.
            press = nil
        case nil:
            break
        }
    }

    private func start(inWindow: Bool = false) {
        if phase == .listening || phase == .working {
            return
        }

        dismissal?.cancel()
        isInWindow = inWindow
        isHandsFree = inWindow

        if !session.isLoggedIn {
            phase = .failed(ServiceError.loggedOut.localizedDescription, .openWindow)
            return
        }

        if !system.hasMicrophone() {
            record(.dictationFailed, problem: .noPermission)
            phase = .failed("Yap needs the microphone.", .openWindow)
            return
        }

        let newDictation = Dictation(session: session, preferences: preferences)
        dictation = newDictation
        isMicrophoneOpen = false
        slip = nil
        focusSearch = nil
        startDate = .now
        levels = LevelTrack()
        phase = .listening
        work = Task { await record(newDictation) }
    }

    private func record(_ dictation: Dictation) async {
        do {
            for try await event in system.recorder.start(microphoneID: preferences.microphoneID) {
                switch event {
                case .levels(let newLevels):
                    levels.add(newLevels)

                    if !isMicrophoneOpen {
                        isMicrophoneOpen = true
                        system.play(.start)
                    }
                case .piece(let audio):
                    dictation.add(audio)
                }
            }
        } catch {
            if !Task.isCancelled {
                fail(error.localizedDescription, problem: .init(error))
            }

            return
        }

        if Task.isCancelled {
            return
        }

        showWorking()
        await complete(dictation)
    }

    private func showWorking() {
        phase = .working
        workStart = .now
        system.play(.stop)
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
                fail("No speech was heard.", problem: .noSpeech)
                return
            }

            record(.dictationFinished, waitingSeconds: workStart.secondsAgo)
            recentTexts.add(result)

            if isInWindow {
                system.play(.done)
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

            record(.dictationFailed, problem: .init(error))
            system.play(.cancel)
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

        system.play(.done)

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

    private func record(
        _ name: AppEvent.Name,
        waitingSeconds: Double? = nil,
        problem: AppEvent.Problem? = nil
    ) {
        let source = isInWindow ? AppEvent.Source.button : isHandsFree ? .handsFree : .hotkey
        UsageStatistics(session: session, preferences: preferences)
            .record(AppEvent(name: name, source: source, waitingSeconds: waitingSeconds, problem: problem))
    }

    private func fail(_ message: String, problem: AppEvent.Problem) {
        record(.dictationFailed, problem: problem)
        system.play(.cancel)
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
