import SwiftUI


/// Ends a recording, and shows how long it is.
struct StopButton: View {
    // The button to cancel is as wide, which keeps what is between them in the middle.
    static let width: CGFloat = 112

    let startDate: Date
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "stop.fill")
                Text(startDate, style: .timer)
                    .monospacedDigit()
            }
        }
        .buttonStyle(.pill(.stop, width: Self.width))
        .accessibilityLabel("Stop")
    }
}
