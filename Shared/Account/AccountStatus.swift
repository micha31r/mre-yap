import Foundation
import Observation


/// The logged-in account and what it has used today.
@Observable
final class AccountStatus {
    private(set) var account: Account?
    private(set) var usage: Usage?
    private(set) var errorMessage: String?

    private let session: Session

    init(session: Session) {
        self.session = session
    }

    func load() async {
        if !session.isLoggedIn {
            account = nil
            usage = nil
            errorMessage = nil
            return
        }

        do {
            (account, usage) = try await session.request { service in
                async let account = service.loadAccount()
                async let usage = service.loadUsage()
                return try await (account, usage)
            }
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
