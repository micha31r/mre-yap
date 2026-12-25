import SwiftUI


/// The instructions as they read, and as Markdown while they are edited.
struct InstructionsCard: View {
    let editor: InstructionsEditor

    // Nil fills the space there is.
    var height: CGFloat?

    @State private var isResetting = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            Group {
                if editor.draft != nil {
                    TextEditor(text: Binding(get: { editor.draft ?? "" }, set: { editor.draft = $0 }))
                        .font(.body.monospaced())
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .accessibilityLabel("Instructions")
                } else {
                    ScrollView {
                        MarkdownText(markdown: editor.saved?.applied ?? "")
                            .lineSpacing(4)
                            .padding(16)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
            .frame(maxHeight: .infinity)
            .frame(height: height)
            .card(padding: 0)
            .overlay {
                if editor.saved == nil && editor.errorMessage == nil {
                    ProgressView()
                }
            }

            ErrorText(message: editor.errorMessage)

            HStack(spacing: 8) {
                if let draft = editor.draft {
                    if draft.unicodeScalars.count > Instructions.maximumLength {
                        Text("\(draft.unicodeScalars.count) of \(Instructions.maximumLength) characters")
                            .font(.callout)
                            .foregroundStyle(Color.danger)
                    }

                    Button("Cancel", action: editor.cancel)
                        .buttonStyle(.pill())
                    Button("Save") {
                        Task { await editor.save() }
                    }
                    .buttonStyle(.pill(.brand))
                    .keyboardShortcut("s")
                    .disabled(!editor.canSave)
                } else {
                    Button("Reset to default") {
                        isResetting = true
                    }
                    .buttonStyle(.pill(.danger))
                    .disabled(editor.saved?.instructions.isEmpty ?? true)
                    Button("Edit", systemImage: "pencil") {
                        editor.draft = editor.saved?.applied
                    }
                    .buttonStyle(.pill())
                    .disabled(editor.saved == nil)
                }
            }
            .disabled(editor.isWorking)
        }
        .confirmationDialog("Reset to default?", isPresented: $isResetting) {
            Button("Reset", role: .destructive) {
                Task { await editor.reset() }
            }
        } message: {
            Text("Your own instructions will be deleted.")
        }
    }
}


struct VocabularyCard: View {
    @Bindable var preferences: Preferences
    var height: CGFloat?

    var body: some View {
        TextEditor(text: $preferences.vocabularyText)
            .scrollContentBackground(.hidden)
            .autocorrectionDisabled()
            .frame(maxHeight: .infinity)
            .frame(height: height)
            .padding(12)
            .card(padding: 0)
            .accessibilityLabel("Names and terms")
    }
}
