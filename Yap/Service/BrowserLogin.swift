import CryptoKit
import Foundation


/// One login through the browser. The browser gets only a hash of the verifier, so the
/// code that comes back is useless to anything but this app.
nonisolated struct BrowserLogin: Sendable {
    static let callbackScheme = "mreyap"

    let verifier: String
    private let state: String

    init(verifier: String = makeSecret(), state: String = makeSecret()) {
        self.verifier = verifier
        self.state = state
    }

    func makeURL(for server: URL) -> URL {
        let challenge = Self.encode(Data(SHA256.hash(data: Data(verifier.utf8))))
        return server.appending(path: "/v1/app_login").appending(queryItems: [
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state),
        ])
    }

    /// Returns nil when the address does not answer this login.
    func readCode(from callback: URL) -> String? {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []

        guard items.first(where: { $0.name == "state" })?.value == state else {
            return nil
        }

        return items.first { $0.name == "code" }?.value
    }

    private static func makeSecret() -> String {
        encode(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }

    // Base64 with the characters that are safe in an address.
    private static func encode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacing("+", with: "-")
            .replacing("/", with: "_")
            .replacing("=", with: "")
    }
}
