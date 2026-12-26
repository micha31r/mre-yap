import SwiftUI


struct InstructionsPage: View {
    let editor: InstructionsEditor
    let preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InstructionsCard(editor: editor)
            Text("Custom knowledge")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            KnowledgeCard(preferences: preferences)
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
