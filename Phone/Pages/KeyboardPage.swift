import SwiftUI


/// Shows how to turn the keyboard on, and whether it is.
struct KeyboardPage: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOn = KeyboardLink().isKeyboardOn
    @State private var isAdded = KeyboardLink().isKeyboardAdded == true
    @State private var isTrying = false

    var body: some View {
        VStack(spacing: 16) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Talk in any app")
                        .font(.largeTitle.weight(.semibold))
                    Text("Turn on Yap’s keyboard in Settings. Full access lets it reach this app.")
                        .foregroundStyle(Color.faded)
                    SettingsPicture()
                        .padding(.top, 16)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            if isOn {
                Label("Yap’s keyboard is on", systemImage: "checkmark.circle.fill")
                    .fontWeight(.medium)
                    .card()
            } else if isAdded {
                Text("Turn on Allow Full Access, then tap Try it.")
                    .card()
            }
            VStack(spacing: 8) {
                Button {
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
                .buttonStyle(.pill())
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
            if scenePhase == .active {
                look()
            }
        }
        .onChange(of: isTrying, look)
    }

    private func look() {
        isOn = KeyboardLink().isKeyboardOn
        isAdded = KeyboardLink().isKeyboardAdded == true
    }
}


private struct TryKeyboardPage: View {
    @State private var text = ""
    @FocusState private var isWriting: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Hold \(Image(systemName: "globe")) below, and choose Yap.")
                .accessibilityLabel("Hold the globe key, and choose Yap.")
                .card()
            TextField("Then say something", text: $text, axis: .vertical)
                .font(.title2)
                .focused($isWriting)
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity, alignment: .top)
                .contentShape(.rect)
                .onTapGesture {
                    isWriting = true
                }
        }
        .settingPage("Try it")
        .onAppear {
            isWriting = true
        }
    }
}
