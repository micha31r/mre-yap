import SwiftUI


struct UsagePage: View {
    let accountStatus: AccountStatus

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ErrorText(message: accountStatus.errorMessage)

                    if let usage = accountStatus.usage {
                        UsageMeters(usage: usage)
                            .card(padding: 20)
                        Text(Usage.describeReset())
                            .font(.footnote)
                            .foregroundStyle(Color.faded)
                            .padding(.horizontal, 20)
                    }
                }
            }
            .settingPage("Usage today")
            .toolbar {
                CloseButton {
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task {
            await accountStatus.load()
        }
    }
}
