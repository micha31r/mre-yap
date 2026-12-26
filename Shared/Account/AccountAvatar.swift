import SwiftUI


/// The first letter of the email address in a circle.
struct AccountAvatar: View {
    let email: String
    let size: CGFloat

    var body: some View {
        Text(email.prefix(1).uppercased())
            .font(.system(size: size * 0.44, weight: .semibold))
            .frame(width: size, height: size)
            .background(Color.ink.opacity(0.12), in: .circle)
            .accessibilityHidden(true)
    }
}
