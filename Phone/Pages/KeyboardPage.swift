import SwiftUI


struct KeyboardPage: View {
    @Environment(\.openURL) private var openURL
    @State private var text = ""

    private static let steps = [
        "Open Settings, then Keyboards",
        "Turn on Yap",
        "Turn on Allow Full Access",
        "Hold 🌐 on the keyboard and choose Yap",
    ]

    var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Self.steps.indices, id: \.self) { index in
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(.callout.weight(.semibold))
                            .frame(width: 30, height: 30)
                            .background(Color.fill, in: .circle)
                        Text(Self.steps[index])
                    }
                    .accessibilityElement(children: .combine)
                }
                Button {
                    openURL(URL(string: UIApplication.openSettingsURLString)!)
                } label: {
                    Text("Open Settings")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.brand))
            }
            .card()
            TextField("Try it here", text: $text, axis: .vertical)
                .lineLimit(3...8)
                .card()
        }
        .settingPage("Keyboard")
    }
}
