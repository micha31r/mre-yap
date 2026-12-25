import SwiftUI


struct UsagePage: View {
    let accountStatus: AccountStatus

    var body: some View {
        PageColumn(title: "Usage today", description: Usage.describeReset()) {
            ErrorText(message: accountStatus.errorMessage)

            if let usage = accountStatus.usage {
                UsageMeters(usage: usage)
                    .card()
            }
        }
        .task {
            await accountStatus.load()
        }
    }
}
