import SwiftUI


/// Shows how to turn the keyboard on, and a place to try it once it is.
struct KeyboardPage: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var isOn = KeyboardLink().isKeyboardOn

    var body: some View {
        Group {
            if isOn {
                TryKeyboardPage()
            } else {
                KeyboardSetupPage()
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                isOn = KeyboardLink().isKeyboardOn
            }
        }
    }
}


private struct KeyboardSetupPage: View {
    @Environment(\.openURL) private var openURL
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
    }
}


private struct TryKeyboardPage: View {
    @Environment(\.openURL) private var openURL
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
        .toolbar {
            // For someone who has not allowed full access yet.
            ToolbarItem(placement: .topBarLeading) {
                Button("Open Settings", systemImage: "gear") {
                    openURL(URL(string: UIApplication.openSettingsURLString)!)
                }
            }
        }
        .onAppear {
            isWriting = true
        }
    }
}
