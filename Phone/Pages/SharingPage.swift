import SwiftUI


/// Asks before Yap sends anything to the companies that turn speech into text.
struct SharingPage: View {
    let model: PhoneModel

    var body: some View {
        VStack(spacing: 16) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Orb(isMoving: true)
                        .frame(width: 64)
                        .padding(.vertical, 24)
                    Text("Allow Yap to send what you say?")
                        .font(.largeTitle.weight(.semibold))
                    Text("Two companies turn your speech into text. Neither trains AI on it.")
                        .foregroundStyle(Color.faded)
                    VStack(alignment: .leading, spacing: 20) {
                        CompanyRow(
                            name: "Deepgram",
                            icon: "waveform",
                            task: "Gets your recordings and names, and writes them down."
                        )
                        Divider()
                        CompanyRow(
                            name: "Anthropic",
                            icon: "text.badge.checkmark",
                            task: "Gets the text, what is around your cursor, your knowledge and "
                                + "instructions, and corrects it with AI."
                        )
                    }
                    .card()
                    .padding(.top, 16)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            Link("Privacy policy", destination: Preferences.website.appending(path: "privacy"))
                .font(.footnote)
                .foregroundStyle(Color.faded)
            VStack(spacing: 8) {
                Button {
                    model.preferences.allowsSharing = true
                    model.dictation.getReady()
                } label: {
                    Text("Allow")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.ink))
                Button {
                    Task { await model.logOut() }
                } label: {
                    Text("Don’t allow")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill())
            }
            .controlSize(.large)
        }
        .padding(16)
    }
}


private struct CompanyRow: View {
    let name: String
    let icon: String
    let task: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.faded)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .fontWeight(.medium)
                Text(task)
                    .foregroundStyle(Color.faded)
            }
        }
    }
}
