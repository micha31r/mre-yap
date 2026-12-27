import SwiftUI


/// Asks before Yap sends anything to the companies that turn speech into text.
struct AgreementPage: View {
    let agreement: DataAgreement
    let logOut: () async -> Void

    @State private var isLoading = true
    @State private var isSigning = false
    @State private var isRefusing = false
    @State private var errorMessage: String?

    var body: some View {
        content
            .opacity(isLoading ? 0 : 1)
            .overlay {
                if isLoading {
                    ProgressView()
                }
            }
            .task {
                try? await agreement.load()
                isLoading = false
            }
            .alert("Yap can’t work without this", isPresented: $isRefusing) {
                Button("Go back", role: .cancel) {
                }
                Button("Log out", role: .destructive) {
                    Task { await logOut() }
                }
            } message: {
                Text("It needs both companies to turn your speech into text.")
            }
    }

    #if os(macOS)
    private var content: some View {
        VStack(spacing: 24) {
            AppName()
                .frame(height: topBarHeight)
            VStack(spacing: 32) {
                explanation
                companies
                VStack(spacing: 24) {
                    privacyPolicy
                    ErrorText(message: errorMessage)
                    HStack(spacing: 8) {
                        refuseButton
                        allowButton
                            .keyboardShortcut(.defaultAction)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(maxWidth: 480)
        .padding([.horizontal, .bottom], 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    #else
    private var content: some View {
        VStack(spacing: 24) {
            AppName()
            ScrollView {
                VStack(spacing: 32) {
                    explanation
                    companies
                }
                .padding(.top, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            privacyPolicy
            ErrorText(message: errorMessage)
            VStack(spacing: 8) {
                allowButton
                refuseButton
            }
            .controlSize(.large)
        }
        .padding(16)
    }
    #endif

    private var explanation: some View {
        VStack(spacing: 16) {
            Text("Data processing")
                .font(.agreementTitle)
                .accessibilityAddTraits(.isHeader)
            Text("Yap sends your data to the companies below to turn your speech into text.")
                .font(.agreementText)
                .foregroundStyle(Color.faded)
                .fixedSize(horizontal: false, vertical: true)
                // Breaks into two lines of a similar length.
                .frame(maxWidth: 350)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16)
    }

    private var companies: some View {
        VStack(spacing: 16) {
            CompanyRow(
                name: "Deepgram",
                task: "Speech to text",
                data: "Receives your recordings and the names and terms you add."
            )
            Divider()
            CompanyRow(
                name: "Anthropic",
                task: "AI correction",
                data: "Receives the text, what is around your cursor, and your names, "
                    + "knowledge and instructions."
            )
        }
        .card()
    }

    private var privacyPolicy: some View {
        Link("Privacy policy", destination: Preferences.website.appending(path: "privacy"))
            .font(.agreementNote)
            .foregroundStyle(Color.faded)
    }

    private var buttonHeight: CGFloat? {
        #if os(macOS)
        40
        #else
        nil
        #endif
    }

    private var allowButton: some View {
        Button {
            Task { await sign() }
        } label: {
            Text("Allow")
                .frame(maxWidth: .infinity)
        }
        .font(.agreementText)
        .buttonStyle(.pill(.ink, height: buttonHeight))
        .disabled(isSigning)
    }

    private var refuseButton: some View {
        Button {
            isRefusing = true
        } label: {
            Text("Don’t allow")
                .frame(maxWidth: .infinity)
        }
        .font(.agreementText)
        .buttonStyle(.pill(height: buttonHeight))
        .disabled(isSigning)
    }

    private func sign() async {
        isSigning = true
        errorMessage = nil

        do {
            try await agreement.sign()
        } catch {
            errorMessage = error.localizedDescription
        }

        isSigning = false
    }
}


private struct CompanyRow: View {
    let name: String
    let task: String
    let data: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                    .font(.agreementText.weight(.medium))
                Spacer()
                Text(task)
                    .font(.agreementNote)
                    .foregroundStyle(Color.faded)
            }
            Text(data)
                .font(.agreementNote)
                .foregroundStyle(Color.faded)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}


/// The Mac's own text styles are too small for a page that only has a few words.
private extension Font {
    #if os(macOS)
    static let agreementTitle = system(size: 34, weight: .semibold)
    static let agreementText = system(size: 17)
    static let agreementNote = system(size: 15)
    #else
    static let agreementTitle = title.weight(.semibold)
    static let agreementText = body
    static let agreementNote = subheadline
    #endif
}
