import SwiftUI


struct InstructionsPage: View {
    let editor: InstructionsEditor
    let preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                PageHeader(
                    title: "Instructions",
                    description: "Help Yap correct mistakes and improve dictation accuracy."
                )
                Spacer()
                InstructionsButtons(editor: editor)
                    .fixedSize()
            }
            InstructionsCard(editor: editor)
            PageHeader(title: "Names and terms", description: "One on each line.")
            VocabularyCard(preferences: preferences)
                .frame(height: 96)
        }
        .pageColumn()
        .task {
            await editor.load()
        }
    }
}
