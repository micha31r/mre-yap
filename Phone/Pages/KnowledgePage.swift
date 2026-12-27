import SwiftUI


struct KnowledgePage: View {
    let preferences: Preferences
    let sync: KnowledgeSync

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ContactsCard(preferences: preferences)
            KnowledgeCard(preferences: preferences, sync: sync)
        }
        .settingPage("Custom knowledge")
    }
}
