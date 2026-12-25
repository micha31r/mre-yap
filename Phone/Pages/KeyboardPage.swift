import SwiftUI


/// Shows the switches to turn on in Settings, and then a place to try the keyboard.
struct KeyboardPage: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var hasOpenedSettings = false
    @State private var isTrying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Talk in any app")
                    .font(.largeTitle.weight(.semibold))
                Text("Turn on Yap’s keyboard in Settings. Full access lets it reach this app.")
                    .foregroundStyle(Color.faded)
            }
            SwitchesPicture()
                .frame(maxHeight: .infinity, alignment: .top)
            VStack(spacing: 8) {
                Button {
                    hasOpenedSettings = true
                    openURL(URL(string: UIApplication.openSettingsURLString)!)
                } label: {
                    Text("Open Settings")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.ink))
                Button {
                    isTrying = true
                } label: {
                    Text("Try it")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.quiet))
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 8)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .settingPage("")
        .navigationDestination(isPresented: $isTrying) {
            TryKeyboardPage()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active && hasOpenedSettings {
                hasOpenedSettings = false
                isTrying = true
            }
        }
    }
}


/// The rows of the Settings app, where one switch after the other turns on.
private struct SwitchesPicture: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var onCount = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "keyboard")
                    .frame(width: 28)
                Text("Keyboards")
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.faded)
            }
            .frame(height: 56)
            makeRow("Yap", isOn: onCount > 0)
            makeRow("Allow Full Access", isOn: onCount > 1)
        }
        .padding(.horizontal, 4)
        .card(padding: 12)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Open Keyboards, then turn on Yap and Allow Full Access.")
        .task {
            if reducesMotion {
                onCount = 2
                return
            }

            while !Task.isCancelled {
                for count in [1, 2, 2, 2, 0] {
                    try? await Task.sleep(for: .seconds(0.9))
                    withAnimation {
                        onCount = count
                    }
                }
            }
        }
    }

    private func makeRow(_ title: String, isOn: Bool) -> some View {
        Toggle(title, isOn: .constant(isOn))
            .tint(.green)
            .frame(height: 56)
            .overlay(alignment: .top) {
                Color.line
                    .frame(height: 1)
            }
            .padding(.leading, 40)
    }
}


private struct TryKeyboardPage: View {
    @State private var text = ""
    @FocusState private var isWriting: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Image(systemName: "globe")
                    .frame(width: 44, height: 44)
                    .background(Color.key, in: .rect(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line))
                Text("Hold this key below, and choose Yap.")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hold the globe key, and choose Yap.")
            TextField("Then say something", text: $text, axis: .vertical)
                .font(.title2)
                .focused($isWriting)
                .frame(maxHeight: .infinity, alignment: .top)
                .contentShape(.rect)
                .onTapGesture {
                    isWriting = true
                }
        }
        .padding(.horizontal, 8)
        .settingPage("Try it")
        .onAppear {
            isWriting = true
        }
    }
}
