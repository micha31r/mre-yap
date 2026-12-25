import AuthenticationServices
import SwiftUI


struct AccountPage: View {
    let model: AppModel

    @State private var account: Account?
    @State private var serverText = ""
    @State private var isLoggingIn = false
    @State private var errorMessage: String?

    private var session: Session {
        model.session
    }

    var body: some View {
        Form {
            Section("Account") {
                if session.isLoggedIn {
                    LabeledContent("Email", value: account?.email ?? "…")
                    Button("Log out") {
                        Task { await session.logOut() }
                    }
                } else {
                    LabeledContent("You are logged out.") {
                        Button("Log in") {
                            Task { await logIn() }
                        }
                    }
                }

                ErrorText(message: errorMessage)
            }

            Section("Server") {
                TextField("Address", text: $serverText)
                    .onSubmit(changeServer)
                HStack {
                    Button("Use the default") {
                        serverText = Preferences.defaultServer.absoluteString
                        changeServer()
                    }
                    .disabled(session.server == Preferences.defaultServer)
                    Spacer()
                    Button("Save", action: changeServer)
                        .disabled(newServer == nil || newServer == session.server)
                }
            }
            .disabled(isLoggingIn)
        }
        .onAppear {
            serverText = session.server.absoluteString
        }
        .task(id: session.token) {
            await loadAccount()
        }
    }

    private var newServer: URL? {
        Preferences.readServer(serverText)
    }

    private func changeServer() {
        guard let newServer, newServer != session.server else {
            return
        }

        model.changeServer(to: newServer)
        serverText = newServer.absoluteString
    }

    private func logIn() async {
        isLoggingIn = true
        errorMessage = nil

        defer {
            isLoggingIn = false
        }

        do {
            try await model.logIn()
        } catch ASWebAuthenticationSessionError.canceledLogin {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadAccount() async {
        account = nil
        errorMessage = nil

        if !session.isLoggedIn {
            return
        }

        do {
            account = try await session.request { try await $0.loadAccount() }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

