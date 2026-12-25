import SwiftUI


struct InstructionsPage: View {
    let session: Session
    let preferences: Preferences

    @State private var saved: Instructions?
    @State private var draft = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        @Bindable var preferences = preferences

        Form {
            Section {
                TextEditor(text: $draft)
                    .font(.body)
                    .frame(minHeight: 180)
                    .disabled(saved == nil)
                    .accessibilityLabel("Your instructions")
                HStack {
                    Button("Start from the default") {
                        draft = saved?.defaultInstructions ?? ""
                    }
                    .disabled((saved?.defaultInstructions ?? "").isEmpty)

                    Button("Use the default") {
                        Task { await save("") }
                    }
                    .disabled(isSaving || (saved?.instructions ?? "").isEmpty)

                    Spacer()

                    if draft.unicodeScalars.count > Instructions.maximumLength {
                        Text("\(draft.unicodeScalars.count) of \(Instructions.maximumLength) characters")
                            .foregroundStyle(.red)
                    }

                    Button("Save") {
                        Task { await save(draft) }
                    }
                    .keyboardShortcut("s")
                    .disabled(!canSave)
                }
                ErrorText(message: errorMessage)
            } header: {
                Text("Your instructions")
                Text(appliedNow)
            }

            Section {
                TextEditor(text: $preferences.vocabularyText)
                    .font(.body)
                    .frame(minHeight: 90)
                    .accessibilityLabel("Names and terms")
            } header: {
                Text("Names and terms")
                Text("One on each line, the most important first.")
            }
        }
        .task(id: session.token) {
            await load()
        }
    }

    private var canSave: Bool {
        guard let saved else {
            return false
        }

        let isShortEnough = draft.unicodeScalars.count <= Instructions.maximumLength
        return !isSaving && isShortEnough && draft != saved.instructions
    }

    private var appliedNow: String {
        guard let saved else {
            return "They say how Yap writes your text."
        }

        if saved.instructions.isEmpty {
            return "The default applies until you save your own."
        }

        return "Your own apply instead of the default."
    }

    private func load() async {
        saved = nil
        draft = ""

        do {
            let loaded = try await session.request { try await $0.loadInstructions() }
            saved = loaded
            draft = loaded.instructions
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save(_ instructions: String) async {
        isSaving = true

        defer {
            isSaving = false
        }

        do {
            try await session.request { try await $0.saveInstructions(instructions) }
            saved = Instructions(
                instructions: instructions,
                defaultInstructions: saved?.defaultInstructions
            )
            draft = instructions
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
