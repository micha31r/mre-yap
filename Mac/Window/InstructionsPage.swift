import SwiftUI


struct InstructionsPage: View {
    let editor: InstructionsEditor
    let preferences: Preferences

    var body: some View {
        PageColumn(title: "Instructions", description: "Help Yap correct mistakes and improve dictation accuracy.") {
            InstructionsCard(editor: editor, height: 300)
            PageHeader(title: "Names and terms", description: "One on each line.")
                .padding(.top, 12)
            VocabularyCard(preferences: preferences, height: 120)
        }
        .task {
            await editor.load()
        }
    }
}
