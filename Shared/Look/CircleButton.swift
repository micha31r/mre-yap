import SwiftUI


struct CircleButton: View {
    let title: String
    let icon: String
    var isMain = false
    var size: CGFloat = 60
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(isMain ? Color.onBrand : .ink)
                .frame(width: size, height: size)
                .background(isMain ? Color.brand : .fill, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
