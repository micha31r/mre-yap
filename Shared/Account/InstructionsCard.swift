import SwiftUI


/// The instructions as they read, and as Markdown while they are edited.
struct InstructionsCard: View {
    let editor: InstructionsEditor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ErrorText(message: editor.errorMessage)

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
            .card(padding: 0)
            .overlay {
                if editor.saved == nil && editor.errorMessage == nil {
                    ProgressView()
                }
            }
        }
    }
}


struct InstructionsButtons: View {
    let editor: InstructionsEditor

    @State private var isResetting = false

    var body: some View {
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
                Button("Reset") {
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
        .confirmationDialog("Reset to default?", isPresented: $isResetting) {
            Button("Reset", role: .destructive) {
                Task { await editor.reset() }
            }
        } message: {
            Text("Your own instructions will be deleted.")
        }
    }
}


struct KnowledgeCard: View {
    @Bindable var preferences: Preferences

    var body: some View {
        TextEditor(text: $preferences.knowledge)
            .scrollContentBackground(.hidden)
            .autocorrectionDisabled()
            .frame(maxHeight: .infinity)
            .padding(12)
            .overlay(alignment: .topLeading) {
                if preferences.knowledge.isEmpty {
                    Text("Names, terms and facts")
                        .foregroundStyle(Color.faded)
                        .padding(16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .card(padding: 0)
            .accessibilityLabel("Custom knowledge")
            .onChange(of: preferences.knowledge) {
                if preferences.knowledge.count > Preferences.longestKnowledge {
                    preferences.knowledge = String(preferences.knowledge.prefix(Preferences.longestKnowledge))
                }
            }
    }
}
