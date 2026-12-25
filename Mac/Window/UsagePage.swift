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
                    .foregroundStyle(Color.faded)
            }
        }
        .task {
            await accountStatus.load()
        }
    }
}
