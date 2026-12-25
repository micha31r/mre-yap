import Foundation
import Observation


@Observable
final class InstructionsEditor {
    private(set) var saved: Instructions?
    private(set) var isWorking = false
    private(set) var errorMessage: String?

    // Nil while the instructions are only shown.
    var draft: String?

    private let session: Session

    var canSave: Bool {
        guard let draft, let saved else {
            return false
        }

        return !isWorking && draft != saved.applied && draft.unicodeScalars.count <= Instructions.maximumLength
    }

    init(session: Session) {
        self.session = session
    }

    func load() async {
        if !session.isLoggedIn {
            saved = nil
            cancel()
            return
        }

        await run { try await $0.loadInstructions() }
    }

    func cancel() {
        draft = nil
        errorMessage = nil
    }

    func save() async {
        guard let draft, let saved else {
            return
        }

        // Empty follows the default instructions, also when they change.
        let instructions = draft == saved.defaultInstructions ? "" : draft

        if await run({ try await $0.saveInstructions(instructions) }) {
            self.draft = nil
        }
    }

    func reset() async {
        if await run({ try await $0.saveInstructions("") }) {
            draft = nil
        }
    }

    @discardableResult
    private func run(_ send: (TranscriptionService) async throws -> Instructions) async -> Bool {
        isWorking = true

        defer {
            isWorking = false
        }

        do {
            saved = try await session.request(send)
            errorMessage = nil
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
