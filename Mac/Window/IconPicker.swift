import SwiftUI


struct IconPicker: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppIcon.allCases, id: \.self) { icon in
                IconButton(icon: icon, isChosen: icon == model.preferences.icon) {
                    model.changeIcon(to: icon)
                }
            }
        }
    }
}


private struct IconButton: View {
    let icon: AppIcon
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            Image(nsImage: icon.image ?? NSImage())
                .resizable()
                .frame(width: 52, height: 52)
                .padding(2)
                .background(isChosen ? Color.fill : .clear, in: .rect(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(icon.name)
        .accessibilityLabel(icon.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
