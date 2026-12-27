import ApplicationServices
import Foundation
import os
import Testing
@testable import Yap


nonisolated final class FakeRecorder: AudioRecorder {
    private let continuation = OSAllocatedUnfairLock<RecorderEvents.Continuation?>(initialState: nil)

    func start(microphoneID: String?) -> RecorderEvents {
        let (events, newContinuation) = RecorderEvents.makeStream()
        continuation.withLock { $0 = newContinuation }
        newContinuation.yield(.levels([0.5]))
        return events
    }

    func stop() {
        let current = continuation.withLock { $0 }
        current?.yield(.piece(Data("audio".utf8)))
        current?.finish()
    }
}


struct DictationControllerTests {
    private final class Mac {
        var focus: FocusedElement?
        var pastedTexts: [String] = []
        var played: [Chime] = []
        let recentTexts = RecentTexts()

        func makeController(session: Session, hasMicrophone: Bool = true) -> DictationController {
            let preferences = Preferences(defaults: UserDefaults(suiteName: UUID().uuidString)!)
            let system = DictationController.System(
                recorder: FakeRecorder(),
                hasMicrophone: { hasMicrophone },
                findFocus: { self.focus },
                paste: { self.pastedTexts.append($0) },
                play: { self.played.append($0) }
            )
            return DictationController(
                session: session,
                preferences: preferences,
                recentTexts: recentTexts,
                system: system
            )
        }
    }

    private let mac = Mac()

    @Test func textGoesIntoTheTextBox() async throws {
        mac.focus = makeFocus(.textBox)
        let controller = mac.makeController(session: makeServer().makeSession())
        try await dictate(with: controller)

        try await waitUntil { mac.pastedTexts == ["Corrected."] }
        #expect(controller.phase == .idle)
        #expect(mac.recentTexts.texts.map(\.text) == ["Corrected."])
    }

    @Test func textWaitsWhenThereIsNoTextBox() async throws {
        mac.focus = makeFocus(.other)
        let controller = mac.makeController(session: makeServer().makeSession())
        try await dictate(with: controller)

        try await waitUntil { controller.phase == .text("Corrected.", note: "Ready to copy") }
        #expect(mac.pastedTexts.isEmpty)
    }

    @Test func textWaitsWhenThePersonMovedToAnotherApp() async throws {
        mac.focus = makeFocus(.textBox)
        let mac = mac
        let server = makeServer(beforeCorrecting: {
            DispatchQueue.main.sync {
                mac.focus = FocusedElement(processID: 2, appName: "Mail", kind: .textBox, element: nil)
            }
        })
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)

        try await waitUntil { controller.phase == .text("Corrected.", note: "Ready to copy") }
        #expect(mac.pastedTexts.isEmpty)
    }

    @Test func textIsPastedAndKeptWhenTheAppDoesNotSayWhatHasTheFocus() async throws {
        mac.focus = makeFocus(.unknown)
        let controller = mac.makeController(session: makeServer().makeSession())
        try await dictate(with: controller)

        try await waitUntil { mac.pastedTexts == ["Corrected."] }
        #expect(controller.phase == .text("Corrected.", note: "Pasted. Copy it if it is missing."))
    }

    @Test func aRecordingFromTheWindowOnlyGoesToTheHistory() async throws {
        mac.focus = makeFocus(.unknown)
        let controller = mac.makeController(session: makeServer().makeSession())
        controller.startInWindow()
        try await Task.sleep(for: .milliseconds(350))
        controller.finish()

        try await waitUntil { mac.recentTexts.texts.map(\.text) == ["Corrected."] }
        #expect(controller.phase == .idle)

        try await dictate(with: controller)
        try await waitUntil { mac.pastedTexts == ["Corrected."] }
    }

    @Test func theTranscriptIsUsedWhenCorrectingFails() async throws {
        mac.focus = makeFocus(.textBox)
        let server = makeServer(correction: .init(status: 502))
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)

        try await waitUntil { mac.pastedTexts == ["um raw words"] }
        #expect(controller.phase == .text("um raw words", note: "Pasted without corrections"))
        #expect(server.countRequests(to: "/v1/correct") == 2)
    }

    @Test func tryingAgainSendsTheSameAudio() async throws {
        mac.focus = makeFocus(.textBox)
        let isBroken = OSAllocatedUnfairLock(initialState: true)
        let server = makeServer(transcription: {
            isBroken.withLock { $0 } ? .init(status: 502, body: #"{"detail": "Broken."}"#) : nil
        })
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)
        try await waitUntil { controller.phase == .failed("Broken.", .tryAgain) }

        isBroken.withLock { $0 = false }
        controller.tryAgain()
        try await waitUntil { mac.pastedTexts == ["Corrected."] }
        let uploads = server.requests.filter { $0.path == "/v1/transcribe" }
        #expect(uploads.count == 3)
        #expect(uploads.allSatisfy { $0.body.contains("\r\naudio\r\n") })
    }

    @Test func aDiscardedDictationCannotBeTriedAgain() async throws {
        let server = makeServer(transcription: { .init(status: 401) })
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)
        try await waitUntil { controller.phase == .failed("Log in to start dictating.", .tryAgain) }

        controller.discard()
        #expect(controller.phase == .idle)
        controller.tryAgain()
        #expect(controller.phase == .idle)
    }

    @Test func aSlipOfTheHotkeySendsNothing() async throws {
        let server = makeServer()
        let controller = mac.makeController(session: server.makeSession())
        controller.handle(.pressed)
        controller.handle(.released)

        try await waitUntil { controller.phase == .idle }
        try await Task.sleep(for: .milliseconds(400))
        #expect(server.countRequests(to: "/v1/transcribe") == 0)
    }

    @Test func twoPressesTalkHandsFreeUntilTheNextOne() async throws {
        mac.focus = makeFocus(.textBox)
        let controller = mac.makeController(session: makeServer().makeSession())
        startHandsFree(with: controller)
        #expect(controller.isHandsFree)

        // Longer than a press may wait for the second one.
        try await Task.sleep(for: .milliseconds(500))
        #expect(controller.phase == .listening)

        controller.handle(.pressed)
        controller.handle(.released)
        try await waitUntil { mac.pastedTexts == ["Corrected."] }

        try await dictate(with: controller)
        #expect(!controller.isHandsFree)
        try await waitUntil { mac.pastedTexts.count == 2 }
    }

    @Test func escapeCancelsAHandsFreeDictation() async throws {
        let server = makeServer()
        let controller = mac.makeController(session: server.makeSession())
        startHandsFree(with: controller)
        try await Task.sleep(for: .milliseconds(350))
        controller.handle(.cancelled)

        #expect(controller.phase == .idle)
        try await Task.sleep(for: .milliseconds(400))
        #expect(server.countRequests(to: "/v1/transcribe") == 0)
    }

    @Test func aShortcutDoesNotEndAHandsFreeDictation() async throws {
        let controller = mac.makeController(session: makeServer().makeSession())
        startHandsFree(with: controller)
        try await Task.sleep(for: .milliseconds(350))
        controller.handle(.pressed)
        controller.handle(.interrupted)
        controller.handle(.interrupted)
        controller.handle(.released)

        try await Task.sleep(for: .milliseconds(300))
        #expect(controller.phase == .listening)
        controller.cancel()
    }

    @Test func everyStepHasASound() async throws {
        mac.focus = makeFocus(.textBox)
        let controller = mac.makeController(session: makeServer().makeSession())
        try await dictate(with: controller)
        try await waitUntil { mac.played == [.start, .stop, .done] }
    }

    @Test func aDictationCanBeCancelledWhileItIsTranscribed() async throws {
        mac.focus = makeFocus(.textBox)
        let server = makeServer(beforeCorrecting: { Thread.sleep(forTimeInterval: 0.3) })
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)
        try await waitUntil { server.countRequests(to: "/v1/correct") == 1 }

        // The hotkey starts nothing before the text is ready.
        controller.handle(.pressed)
        controller.handle(.released)
        #expect(controller.phase == .working)

        controller.cancel()
        #expect(controller.phase == .idle)
        try await Task.sleep(for: .milliseconds(500))
        #expect(mac.pastedTexts.isEmpty)
        #expect(mac.played == [.start, .stop, .cancel])
    }

    @Test func escapeCancelsAndTheNextDictationWorks() async throws {
        mac.focus = makeFocus(.textBox)
        let controller = mac.makeController(session: makeServer().makeSession())
        controller.handle(.pressed)
        try await Task.sleep(for: .milliseconds(350))
        controller.handle(.cancelled)
        #expect(controller.phase == .idle)

        try await dictate(with: controller)
        try await waitUntil { !mac.pastedTexts.isEmpty }
        #expect(mac.pastedTexts == ["Corrected."])
    }

    @Test func aShortcutCancelsOnlyAtTheStart() async throws {
        let controller = mac.makeController(session: makeServer().makeSession())
        controller.handle(.pressed)
        controller.handle(.interrupted)
        #expect(controller.phase == .idle)

        controller.handle(.pressed)
        try await Task.sleep(for: .milliseconds(550))
        controller.handle(.interrupted)
        #expect(controller.phase == .listening)
        controller.handle(.cancelled)
    }

    @Test func dictatingNeedsAnAccount() async throws {
        let session = makeServer().makeSession()
        let controller = mac.makeController(session: session)
        await session.logOut()
        controller.handle(.pressed)

        #expect(controller.phase == .failed("Log in to start dictating.", .openWindow))
    }

    @Test func theStatisticsKnowHowADictationWent() async throws {
        let server = makeServer()
        let controller = mac.makeController(session: server.makeSession())
        try await dictate(with: controller)
        try await waitUntil { server.readEvents() == ["dictation.finished hotkey"] }

        controller.dismiss()
        controller.startInWindow()
        controller.cancel()
        try await waitUntil {
            server.readEvents() == ["dictation.finished hotkey", "dictation.cancelled button"]
        }
    }

    @Test func theStatisticsKnowWhyADictationFailed() async throws {
        let server = makeServer()
        let controller = mac.makeController(session: server.makeSession(), hasMicrophone: false)
        controller.handle(.pressed)
        try await waitUntil { server.readEvents() == ["dictation.failed hotkey no_permission"] }
    }

    @Test func aSlipOfTheHotkeyIsNoDictation() async throws {
        let server = makeServer()
        let controller = mac.makeController(session: server.makeSession())
        controller.handle(.pressed)
        controller.handle(.released)
        try await waitUntil { controller.phase == .idle }

        controller.handle(.pressed)
        controller.handle(.interrupted)
        #expect(controller.phase == .idle)
        #expect(server.readEvents().isEmpty)
    }

    private func makeFocus(_ kind: FocusedElement.Kind) -> FocusedElement {
        FocusedElement(processID: 1, appName: "Notes", kind: kind, element: nil)
    }

    private func makeServer(
        transcription: @escaping @Sendable () -> FakeServer.Reply? = { nil },
        correction: FakeServer.Reply = .init(body: #"{"text": "Corrected."}"#),
        beforeCorrecting: @escaping @Sendable () -> Void = {}
    ) -> FakeServer {
        FakeServer { request in
            switch request.path {
            case "/v1/transcribe":
                return transcription() ?? .init(body: #"{"transcript": "um raw words"}"#)
            case "/v1/correct":
                beforeCorrecting()
                return correction
            default:
                return .init()
            }
        }
    }

    private func startHandsFree(with controller: DictationController) {
        controller.handle(.pressed)
        controller.handle(.released)
        controller.handle(.pressed)
        controller.handle(.released)
    }

    private func dictate(with controller: DictationController) async throws {
        controller.handle(.pressed)
        #expect(controller.phase == .listening)
        try await Task.sleep(for: .milliseconds(350))
        controller.handle(.released)
    }
}
