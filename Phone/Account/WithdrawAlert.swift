import SwiftUI


extension View {
    /// Asks before the person takes back the DataAgreement.
    func withdrawAlert(isPresented: Binding<Bool>, agreement: DataAgreement) -> some View {
        modifier(WithdrawAlert(isPresented: isPresented, agreement: agreement))
    }
}


private struct WithdrawAlert: ViewModifier {
    @Binding var isPresented: Bool
    let agreement: DataAgreement

    @State private var hasFailed = false

    func body(content: Content) -> some View {
        content
            .alert("Stop data processing?", isPresented: $isPresented) {
                Button("Cancel", role: .cancel) {
                }
                Button("Stop", role: .destructive) {
                    Task { await withdraw() }
                }
            } message: {
                Text(
                    "Yap can’t turn speech into text without third-party processors: Deepgram and Anthropic. "
                        + "You can’t dictate until you allow it again."
                )
            }
            .alert("The server cannot be reached", isPresented: $hasFailed) {
            } message: {
                Text("Try again later, or log out.")
            }
    }

    private func withdraw() async {
        do {
            try await agreement.withdraw()
        } catch {
            hasFailed = true
        }
    }
}
