import AuthenticationServices
import SwiftUI


struct LoginView: View {
    let session: Session
    let preferences: Preferences
    let personalData: PersonalData

    @Environment(\.webAuthenticationSession) private var browser
    @State private var isLoggingIn = false
    @State private var errorMessage: String?
    @State private var isChoosingServer = false
    @State private var serverText = ""

    var body: some View {
        content
            .alert("Server", isPresented: $isChoosingServer) {
                TextField("Address", text: $serverText)
                Button("Save") {
                    changeServer(to: Preferences.readServer(serverText))
                }
                Button("Use the default") {
                    changeServer(to: Preferences.defaultServer)
                }
                Button("Cancel", role: .cancel) {
                }
            }
    }

    #if os(macOS)
    private var content: some View {
        VStack(spacing: 24) {
            name
                .frame(height: topBarHeight)
            Text("You talk. Yap types.")
                .font(.system(size: 48, weight: .semibold))
                .tracking(-1.5)
            logInButton
                .keyboardShortcut(.defaultAction)
                .frame(width: 160)
            ErrorText(message: errorMessage)
            LoginDemo()
                .frame(maxWidth: 1056, maxHeight: 560)
                .padding(.top, 8)
        }
        .padding([.horizontal, .bottom], 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    #else
    private var content: some View {
        VStack(spacing: 24) {
            name
            LoginDemo()
                .frame(maxHeight: 480)
                .layoutPriority(1)
            Text("You talk. Yap types.")
                .font(.system(size: 34, weight: .semibold))
                .tracking(-1)
                .padding(.vertical, 12)
                .frame(maxHeight: .infinity)
            ErrorText(message: errorMessage)
            logInButton
                .controlSize(.large)
        }
        .padding(16)
    }
    #endif

    private var name: some View {
        AppName()
            .contentShape(.rect)
            .contextMenu {
                Button("Change server…") {
                    serverText = session.server.absoluteString
                    isChoosingServer = true
                }
                .disabled(isLoggingIn)
            }
    }

    private var logInButton: some View {
        Button {
            Task { await logIn() }
        } label: {
            Text("Log in")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.pill(.ink))
        .disabled(isLoggingIn)
    }

    private func changeServer(to server: URL?) {
        guard let server else {
            errorMessage = "Enter an https address."
            return
        }

        errorMessage = nil
        forgetAgreement()
        preferences.server = server
        session.changeServer(to: server)
    }

    private func forgetAgreement() {
        #if os(iOS)
        preferences.signedVersion = nil
        #endif
    }

    private func logIn() async {
        isLoggingIn = true
        errorMessage = nil

        defer {
            isLoggingIn = false
        }

        do {
            let login = BrowserLogin()
            let callback = try await browser.authenticate(
                using: login.makeURL(for: session.server),
                callbackURLScheme: BrowserLogin.callbackScheme
            )

            // The last account to log in may have been another one.
            forgetAgreement()
            try await session.logIn(with: login, callback: callback, prepare: personalData.handOver)
        } catch ASWebAuthenticationSessionError.canceledLogin {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
