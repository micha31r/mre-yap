import Foundation
import Observation


/// The logged-in account and what it has used today.
@Observable
final class AccountStatus {
    private(set) var account: Account?
    private(set) var usage: Usage?
    private(set) var errorMessage: String?

    let knowledgeSync: KnowledgeSync

    private let session: Session
    private let personalData: PersonalData

    init(session: Session, personalData: PersonalData) {
        self.session = session
        self.personalData = personalData
        knowledgeSync = KnowledgeSync(session: session, preferences: personalData.preferences)
    }

    func load() async {
        guard let token = session.token else {
            account = nil
            usage = nil
            errorMessage = nil
            return
        }

        do {
            let (newAccount, newUsage) = try await session.request { service in
                async let account = service.loadAccount()
                async let usage = service.loadUsage()
                return try await (account, usage)
            }

            // Another account may have logged in while this request was on its way.
            if session.token != token {
                return
            }

            personalData.handOver(to: newAccount)
            account = newAccount
            usage = newUsage
            errorMessage = nil
            knowledgeSync.token = token
            await knowledgeSync.sync()
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
