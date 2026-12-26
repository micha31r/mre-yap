import SwiftUI


struct UsagePage: View {
    let accountStatus: AccountStatus

    var body: some View {
        PageColumn(title: "Usage today") {
            ErrorText(message: accountStatus.errorMessage)

            if let usage = accountStatus.usage {
                SettingsSection(title: Usage.describeReset()) {
                    UsageMeters(usage: usage)
                }
            }
        }
        .task {
            await accountStatus.load()
        }
    }
}
