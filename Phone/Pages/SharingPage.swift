import SwiftUI


/// Asks before Yap sends anything to the companies that turn speech into text.
struct SharingPage: View {
    let model: PhoneModel

    var body: some View {
        VStack(spacing: 24) {
            AppName()
            ScrollView {
                VStack(spacing: 32) {
                    VStack(spacing: 8) {
                        Text("Data processing")
                            .font(.title.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text("Yap sends your data to the companies below to turn your speech into text.")
                            .foregroundStyle(Color.faded)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    VStack(spacing: 16) {
                        CompanyRow(
                            name: "Deepgram",
                            task: "Speech to text",
                            data: "Receives your recordings and saved names."
                        )
                        Divider()
                        CompanyRow(
                            name: "Anthropic",
                            task: "AI correction",
                            data: "Receives the text, what is around your cursor, and your names, "
                                + "knowledge and instructions."
                        )
                        Divider()
                        Link(destination: Preferences.website.appending(path: "privacy")) {
                            HStack {
                                Text("Privacy policy")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .foregroundStyle(Color.faded)
                            }
                            .contentShape(.rect)
                        }
                    }
                    .card()
                }
                .padding(.top, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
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
    let task: String
    let data: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                    .fontWeight(.medium)
                Spacer()
                Text(task)
                    .font(.subheadline)
                    .foregroundStyle(Color.faded)
            }
            Text(data)
                .font(.subheadline)
                .foregroundStyle(Color.faded)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
