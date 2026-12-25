import SwiftUI


struct InstructionsPage: View {
    let editor: InstructionsEditor
    let preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InstructionsCard(editor: editor)
            VStack(alignment: .leading, spacing: 2) {
                Text("Names and terms")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("One on each line.")
                    .foregroundStyle(Color.faded)
            }
            VocabularyCard(preferences: preferences)
                .frame(height: 96)
        }
        .pageColumn()
        .topBar(title: "Edit instructions") {
            InstructionsButtons(editor: editor)
        }
        .task {
            await editor.load()
        }
    }
}
