import SwiftUI


struct InstructionsPage: View {
    let editor: InstructionsEditor
    let preferences: Preferences
    let sync: KnowledgeSync

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            InstructionsCard(editor: editor)
            Text("Custom knowledge")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ContactsCard(preferences: preferences)
            KnowledgeCard(preferences: preferences, sync: sync)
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
