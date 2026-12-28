import Foundation
import os
import Testing
@testable import Yap


nonisolated final class FakeOpenRecorder: OpenRecorder {
    private struct State {
        var continuation: RecorderEvents.Continuation?
        var isOpen = false
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var isOpen: Bool {
        state.withLock { $0.isOpen }
    }

    func open() {
        state.withLock { $0.isOpen = true }
    }

    func start() -> RecorderEvents {
        let (events, continuation) = RecorderEvents.makeStream()
        state.withLock { $0 = State(continuation: continuation, isOpen: true) }
        continuation.yield(.levels([0.5]))
        return events
    }

    func stop() {
        let continuation = state.withLock { $0.continuation }
        continuation?.yield(.piece(Data("audio".utf8)))
        continuation?.finish()
    }

    func close() {
        state.withLock { $0.isOpen = false }
    }
}


private final class FakeSpeaker {
    var played: [Chime] = []
}


/// The signals between the app and the keyboard reach every link, so these tests run one
/// after the other.
@Suite(.serialized)
struct PhoneDictationTests {
    private let recorder = FakeOpenRecorder()
    private let recentTexts = RecentTexts()
    private let speaker = FakeSpeaker()
    private let link: KeyboardLink

    init() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        link = KeyboardLink(folder: folder)
    }

    @Test func aDictationFromTheAppBecomesARecentText() async throws {
        let dictation = makeDictation(server: makeServer())
        dictation.start()
        #expect(dictation.phase == .listening)
        dictation.finish()

        try await waitUntil { dictation.phase == .idle }
        #expect(recentTexts.texts.map(\.text) == ["Corrected."])
        #expect(!recorder.isOpen)
        #expect(link.readStatus() == nil)
    }

    @Test func aDictationFromTheKeyboardWaitsForIt() async throws {
        let server = makeServer()
        let dictation = makeDictation(server: server)
        dictation.start(forKeyboard: true)
        #expect(link.readStatus()?.phase == .listening(since: dictation.startDate))
        link.write(CorrectionContext(textBeforeCursor: "Dear Priya,"))
        link.send(.finish)

        try await waitUntil { link.readStatus()?.phase == .text("Corrected.") }
        #expect(recentTexts.texts.map(\.text) == ["Corrected."])
        #expect(server.requests.last { $0.path == "/v1/correct" }?.body.contains("Dear Priya,") == true)

        link.send(.textReceived)
        try await waitUntil { link.readStatus()?.phase == .ready }
        link.send(.start)
        try await waitUntil { dictation.phase == .listening && dictation.isForKeyboard }
        link.send(.cancel)
        try await waitUntil { link.readStatus()?.phase == .ready }
    }

    @Test func theMicrophoneStaysOpenForTheKeyboard() async throws {
        let dictation = makeDictation(server: makeServer(), isKeyboardOn: true)
        dictation.getReady()
        #expect(recorder.isOpen)
        link.send(.statusWanted)
        try await waitUntil { link.readStatus()?.phase == .ready }

        dictation.start()
        dictation.finish()
        try await waitUntil { dictation.phase == .idle }
        #expect(recorder.isOpen)

        dictation.closeMicrophone()
        #expect(!recorder.isOpen)
        #expect(link.readStatus() == nil)
    }

    @Test func theMicrophoneStaysClosedWithoutTheKeyboardOrALogin() async throws {
        makeDictation(server: makeServer()).getReady()
        #expect(!recorder.isOpen)

        let session = makeServer().makeSession()
        await session.logOut()
        makeDictation(session: session, isKeyboardOn: true).getReady()
        #expect(!recorder.isOpen)
    }

    @Test func theAppAnswersOnlyWhenItCanRecordForTheKeyboard() async throws {
        let dictation = makeDictation(server: makeServer(), isKeyboardOn: true)
        link.send(.statusWanted)
        try await Task.sleep(for: .milliseconds(200))
        #expect(link.readStatus() == nil)

        dictation.start()
        try await waitUntil { recorder.isOpen }
        link.send(.statusWanted)
        try await Task.sleep(for: .milliseconds(200))
        #expect(link.readStatus() == nil)
    }

    @Test func everyStepHasASound() async throws {
        let dictation = makeDictation(server: makeServer())
        dictation.start()
        try await waitUntil { speaker.played == [.start] }
        dictation.finish()
        try await waitUntil { speaker.played == [.start, .stop, .done] }

        speaker.played = []
        link.send(.start)
        try await waitUntil { speaker.played == [.start] }
        link.send(.cancel)
        try await waitUntil { speaker.played == [.start, .cancel] }
        dictation.cancel()
        #expect(speaker.played == [.start, .cancel])
    }

    @Test func aFailedDictationCanBeTriedAgain() async throws {
        let isBroken = OSAllocatedUnfairLock(initialState: true)
        let server = makeServer(transcription: {
            isBroken.withLock { $0 } ? .init(status: 502, body: #"{"detail": "Broken."}"#) : nil
        })
        let dictation = makeDictation(server: server)
        dictation.start()
        dictation.finish()
        try await waitUntil { dictation.phase == .failed("Broken.", .tryAgain) }

        isBroken.withLock { $0 = false }
        dictation.tryAgain()
        try await waitUntil { dictation.phase == .idle }
        #expect(recentTexts.texts.map(\.text) == ["Corrected."])
    }

    @Test func theKeyboardCanTryAgain() async throws {
        let isBroken = OSAllocatedUnfairLock(initialState: true)
        let server = makeServer(transcription: {
            isBroken.withLock { $0 } ? .init(status: 502, body: #"{"detail": "Broken."}"#) : nil
        })
        let dictation = makeDictation(server: server)
        dictation.start(forKeyboard: true)
        link.write(CorrectionContext(textBeforeCursor: "Dear Priya,"))
        link.send(.finish)
        try await waitUntil { link.readStatus()?.phase == .failed("Broken.", canTryAgain: true) }

        isBroken.withLock { $0 = false }
        link.send(.tryAgain)
        try await waitUntil { link.readStatus()?.phase == .text("Corrected.") }
        #expect(server.requests.last { $0.path == "/v1/correct" }?.body.contains("Dear Priya,") == true)
        #expect(link.takeContext() == nil)
    }

    @Test func aTextStaysWhenACallTakesTheMicrophone() async throws {
        let dictation = makeDictation(server: makeServer())
        dictation.start(forKeyboard: true)
        try await waitUntil { recorder.isOpen }
        recorder.stop()
        recorder.close()

        try await waitUntil { link.readStatus()?.isText == true }
        link.send(.statusWanted)
        try await Task.sleep(for: .milliseconds(200))
        #expect(link.readStatus()?.phase == .text("Corrected."))
    }

    @Test func theKeyboardLosesATextThatIsDiscarded() async throws {
        let dictation = makeDictation(server: makeServer(), isKeyboardOn: true)
        dictation.start(forKeyboard: true)
        link.send(.finish)
        try await waitUntil { link.readStatus()?.isText == true }

        dictation.discard()
        #expect(link.readStatus() == nil)
        #expect(!recorder.isOpen)
    }

    @Test func theKeysVibrateUntilThePersonTurnsItOff() {
        #expect(link.isVibrating)
        link.setVibrating(false)
        #expect(!link.isVibrating)
        link.setVibrating(true)
        #expect(link.isVibrating)
    }

    @Test func theKeyboardOpensTheAppWhenTheLoginHasEnded() async throws {
        let session = makeServer().makeSession()
        let dictation = makeDictation(session: session)
        dictation.start(forKeyboard: true)
        link.send(.finish)
        try await waitUntil { link.readStatus()?.isText == true }

        await session.logOut()
        link.send(.start)
        try await waitUntil { link.readStatus() == nil }
        #expect(!recorder.isOpen)
    }

    @Test func cancellingSendsNothingAndClosesTheMicrophone() async throws {
        let server = makeServer()
        let dictation = makeDictation(server: server)
        dictation.start()
        try await waitUntil { recorder.isOpen }
        dictation.cancel()

        #expect(dictation.phase == .idle)
        #expect(!recorder.isOpen)
        try await Task.sleep(for: .milliseconds(300))
        #expect(server.countRequests(to: "/v1/transcribe") == 0)
    }

    @Test func silenceShowsAMessageThatGoesAway() async throws {
        let server = makeServer(transcription: { .init(body: #"{"transcript": ""}"#) })
        let dictation = makeDictation(server: server)
        dictation.start(forKeyboard: true)
        link.send(.finish)

        try await waitUntil { link.readStatus()?.phase == .failed("No speech was heard.", canTryAgain: false) }
        try await waitUntil { dictation.phase == .idle && link.readStatus()?.phase == .ready }
    }

    @Test func dictatingNeedsTheMicrophone() async throws {
        let dictation = makeDictation(server: makeServer(), hasMicrophone: false)
        dictation.start()
        try await waitUntil { dictation.phase == .failed("Yap needs the microphone.", .openSettings) }
    }

    @Test func theStatisticsKnowHowADictationWent() async throws {
        let server = makeServer()
        let dictation = makeDictation(server: server)
        dictation.start(forKeyboard: true)
        link.send(.finish)
        try await waitUntil { server.readEvents() == ["dictation.finished keyboard"] }

        dictation.start()
        dictation.cancel()
        dictation.cancel()
        try await waitUntil {
            server.readEvents() == ["dictation.finished keyboard", "dictation.cancelled button"]
        }
    }

    @Test func theStatisticsKnowWhyADictationFailed() async throws {
        let server = makeServer(transcription: { .init(body: #"{"transcript": ""}"#) })
        let dictation = makeDictation(server: server)
        dictation.start()
        dictation.finish()
        try await waitUntil { server.readEvents() == ["dictation.failed button no_speech"] }
    }

    @Test func nothingIsRecordedBeforeTheCurrentVersionIsSigned() {
        let dictation = makeDictation(server: makeServer(), isKeyboardOn: true, allowsDataProcessing: false)
        dictation.getReady()
        dictation.start()
        #expect(dictation.phase == .idle)
        #expect(!recorder.isOpen)
    }

    @Test func withdrawingStopsADictation() async throws {
        let server = makeServer()
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let dictation = makeDictation(session: server.makeSession(), preferences: preferences)
        dictation.start()
        try await waitUntil { recorder.isOpen }

        preferences.signedVersion = nil
        dictation.followAgreement()
        #expect(dictation.phase == .idle)
        #expect(!recorder.isOpen)
        try await Task.sleep(for: .milliseconds(300))
        #expect(server.countRequests(to: "/v1/transcribe") == 0)
    }

    @Test func aFailedDictationStaysDuringALogin() async throws {
        let server = makeServer(transcription: { .init(status: 401, body: "{}") })
        let session = server.makeSession()
        let preferences = Preferences(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let dictation = makeDictation(session: session, preferences: preferences)
        dictation.start()
        dictation.finish()
        let failed = PhoneDictation.Phase.failed("Log in to start dictating.", .tryAgain)
        try await waitUntil { dictation.phase == failed && !session.isLoggedIn }

        preferences.signedVersion = nil
        dictation.followAgreement()
        dictation.tryAgain()
        #expect(dictation.phase == failed)

        preferences.signedVersion = DataAgreement.version
        dictation.followAgreement()
        dictation.tryAgain()
        #expect(dictation.phase == .working)
        try await waitUntil { dictation.phase == failed }
    }

    private func makeDictation(
        server: FakeServer,
        hasMicrophone: Bool = true,
        isKeyboardOn: Bool = false,
        allowsDataProcessing: Bool = true
    ) -> PhoneDictation {
        makeDictation(
            session: server.makeSession(),
            hasMicrophone: hasMicrophone,
            isKeyboardOn: isKeyboardOn,
            allowsDataProcessing: allowsDataProcessing
        )
    }

    private func makeDictation(
        session: Session,
        hasMicrophone: Bool = true,
        isKeyboardOn: Bool = false,
        allowsDataProcessing: Bool = true,
        preferences: Preferences = Preferences(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    ) -> PhoneDictation {
        preferences.signedVersion = allowsDataProcessing ? DataAgreement.version : "2020-01-01"

        return PhoneDictation(
            session: session,
            preferences: preferences,
            recentTexts: recentTexts,
            system: .init(
                recorder: recorder,
                requestMicrophone: { hasMicrophone },
                hasMicrophone: { hasMicrophone },
                link: link,
                isKeyboardOn: { isKeyboardOn },
                play: { speaker.played.append($0) },
                messageDuration: .milliseconds(200)
            )
        )
    }

    private func makeServer(
        transcription: @escaping @Sendable () -> FakeServer.Reply? = { nil }
    ) -> FakeServer {
        FakeServer { request in
            switch request.path {
            case "/v1/transcribe":
                transcription() ?? .init(body: #"{"transcript": "um raw words"}"#)
            case "/v1/correct":
                .init(body: #"{"text": "Corrected."}"#)
            default:
                .init()
            }
        }
    }
}
