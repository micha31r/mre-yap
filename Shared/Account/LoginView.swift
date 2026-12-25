import AuthenticationServices
import SwiftUI


struct LoginView: View {
    let session: Session
    let preferences: Preferences

    @Environment(\.webAuthenticationSession) private var browser
    @State private var isLoggingIn = false
    @State private var errorMessage: String?
    @State private var isChoosingServer = false
    @State private var serverText = ""

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 20) {
                Orb(isMoving: true)
                    .frame(width: 56)
                Text("Log in to Yap")
                    .font(.title2.weight(.semibold))
                Button {
                    Task { await logIn() }
                } label: {
                    Text("Log in")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.pill(.brand))
                .keyboardShortcut(.defaultAction)
                .disabled(isLoggingIn)
                ErrorText(message: errorMessage)
            }
            .card(padding: 24)
            .frame(maxWidth: 320)
            Spacer()
            Button(session.server.host() ?? "Server") {
                serverText = session.server.absoluteString
                isChoosingServer = true
            }
            .buttonStyle(.plain)
            .font(.callout)
            .foregroundStyle(Color.faded)
            .disabled(isLoggingIn)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    private func changeServer(to server: URL?) {
        guard let server else {
            errorMessage = "Enter an https address."
            return
        }

        errorMessage = nil
        preferences.server = server
        session.changeServer(to: server)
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
            try await session.logIn(with: login, callback: callback)
        } catch ASWebAuthenticationSessionError.canceledLogin {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
