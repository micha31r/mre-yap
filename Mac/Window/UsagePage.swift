import SwiftUI


struct UsagePage: View {
    let accountStatus: AccountStatus

    var body: some View {
        PageColumn(title: "Usage today") {
            ErrorText(message: accountStatus.errorMessage)

            if let usage = accountStatus.usage {
                UsageMeters(usage: usage)
                    .card()
                Text(Usage.describeReset())
                    .font(.footnote)
                    .foregroundStyle(Color.faded)
                    .padding(.horizontal, 16)
                    .padding(.top, -8)
            }
        }
        .task {
            await accountStatus.load()
        }
    }
}
