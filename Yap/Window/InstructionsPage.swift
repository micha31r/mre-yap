import SwiftUI


struct InstructionsPage: View {
    let session: Session
    let preferences: Preferences

    // Nil until the person changes the text. The window keeps it when they visit another
    // page.
    @Binding var draft: String?

    @State private var saved: Instructions?
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        @Bindable var preferences = preferences

        Form {
            Section {
                TextEditor(text: Binding(get: { text }, set: { draft = $0 }))
                    .font(.body)
                    .frame(minHeight: 180)
                    .disabled(saved == nil)
                    .accessibilityLabel("Your instructions")
                HStack {
                    Button("Use the default") {
                        Task { await save("") }
                    }
                    .disabled(saved == nil || isSaving || text == saved?.defaultInstructions)

                    Spacer()

                    if text.unicodeScalars.count > Instructions.maximumLength {
                        Text("\(text.unicodeScalars.count) of \(Instructions.maximumLength) characters")
                            .foregroundStyle(.red)
                    }

                    Button("Save") {
                        Task { await save(text) }
                    }
                    .keyboardShortcut("s")
                    .disabled(!canSave)
                }
                ErrorText(message: errorMessage)
            } header: {
                Text("Your instructions")
                Text("They say how Yap writes your text.")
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

    private var text: String {
        draft ?? saved?.applied ?? ""
    }

    private var canSave: Bool {
        guard let saved else {
            return false
        }

        let isShortEnough = text.unicodeScalars.count <= Instructions.maximumLength
        return !isSaving && isShortEnough && text != saved.applied
    }

    private func load() async {
        saved = nil

        do {
            saved = try await session.request { try await $0.loadInstructions() }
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
            saved = try await session.request { try await $0.saveInstructions(instructions) }
            draft = nil
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
