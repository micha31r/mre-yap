import SwiftUI


/// Shown when the keyboard has opened the app to record. The person goes back to the app
/// they were writing in and keeps talking.
struct ReturnPage: View {
    let dictation: PhoneDictation

    @State private var isSwiped = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Orb(isMoving: true)
                .frame(width: 96)
            VStack(spacing: 8) {
                Text("Listening")
                    .font(.title.weight(.semibold))
                Text("Swipe back to your app and keep talking.")
                    .foregroundStyle(Color.faded)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            ListeningBar(dictation: dictation)
            Capsule()
                .fill(Color.line)
                .frame(width: 200, height: 6)
                .overlay {
                    Circle()
                        .fill(Color.brand)
                        .frame(width: 28)
                        .offset(x: isSwiped ? 86 : -86)
                        .opacity(isSwiped ? 0.2 : 1)
                }
                .padding(.vertical, 16)
                .accessibilityHidden(true)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Color.ink)
        .background(Color.page)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: false)) {
                isSwiped = true
            }
        }
    }
}
