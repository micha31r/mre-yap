import SwiftUI


/// The instructions as they read, and as Markdown while they are edited.
struct InstructionsCard: View {
    let editor: InstructionsEditor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ErrorText(message: editor.errorMessage)

            Group {
                if editor.draft != nil {
                    LongTextEditor(
                        text: Binding {
                            editor.draft ?? ""
                        } set: { draft in
                            // The keyboard may still correct a word after saving.
                            if editor.draft != nil {
                                editor.draft = draft
                            }
                        },
                        isMonospaced: true
                    )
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
        .alert("Reset to default?", isPresented: $isResetting) {
            Button("Cancel", role: .cancel) {
            }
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
    let sync: KnowledgeSync

    var body: some View {
        LongTextEditor(text: $preferences.knowledge)
            .frame(maxHeight: .infinity)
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

                sync.syncSoon()
            }
            .onAppear {
                // Goes on when the person leaves the page.
                Task { await sync.sync() }
            }
    }
}
