import Foundation
import notify


/// How the app and its keyboard talk: small files in a folder that both can open, and a
/// signal when there is something to read or do.
nonisolated struct KeyboardLink: Sendable {
    enum Signal: String {
        case statusChanged
        case statusWanted
        case start
        case finish
        case cancel
        case tryAgain
        case textReceived
    }

    struct Status: Codable, Equatable {
        enum Phase: Codable, Equatable {
            case ready
            case listening(since: Date)
            case working
            case text(String)
            case failed(String, canTryAgain: Bool)
        }

        var phase: Phase
        var levels: [Float] = []
        var date = Date.now

        // The keyboard asks for the status every second, and the app answers while it can
        // take a dictation. A text waits for longer.
        var isCurrent: Bool {
            date.timeIntervalSinceNow > (isText ? -5 * 60 : -3)
        }

        var isText: Bool {
            if case .text = phase {
                return true
            }

            return false
        }
    }

    static let dictationURL = URL(string: "mreyap://dictate")!

    private static let group = "group.to.mre.yap"

    let folder: URL?

    init(folder: URL? = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)) {
        self.folder = folder
    }

    func readStatus() -> Status? {
        read("status.json")
    }

    func write(_ status: Status) {
        write(status, to: "status.json")
        send(.statusChanged)
    }

    /// Returns the text around the cursor once, and removes it.
    func takeContext() -> CorrectionContext? {
        let context: CorrectionContext? = read("context.json")
        remove("context.json")
        return context
    }

    func write(_ context: CorrectionContext) {
        write(context, to: "context.json")
    }

    /// Whether the keyboard is turned on in Settings. Apple does not document this list, so
    /// without it the app relies on the keyboard having been open.
    var isKeyboardOn: Bool {
        if let app = Bundle.main.bundleIdentifier,
           let keyboards = UserDefaults.standard.stringArray(forKey: "AppleKeyboards") {
            return keyboards.contains("\(app).keyboard")
        }

        return folder.map { FileManager.default.fileExists(atPath: $0.appending(path: "keyboard").path()) } ?? false
    }

    func registerKeyboard() {
        if let folder {
            try? Data().write(to: folder.appending(path: "keyboard"))
        }
    }

    /// Removes everything that was dictated or read around the cursor.
    func clear() {
        remove("status.json")
        remove("context.json")
        send(.statusChanged)
    }

    func send(_ signal: Signal) {
        notify_post(makeName(signal))
    }

    func observe(_ signal: Signal, action: @escaping @MainActor () -> Void) {
        var token: Int32 = 0
        notify_register_dispatch(makeName(signal), &token, .main) { _ in
            MainActor.assumeIsolated {
                action()
            }
        }
    }

    private func makeName(_ signal: Signal) -> String {
        "\(Self.group).\(signal.rawValue)"
    }

    private func read<Content: Decodable>(_ name: String) -> Content? {
        guard let folder, let data = try? Data(contentsOf: folder.appending(path: name)) else {
            return nil
        }

        return try? JSONDecoder().decode(Content.self, from: data)
    }

    private func remove(_ name: String) {
        if let folder {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }

    private func write(_ content: some Encodable, to name: String) {
        if let folder {
            try? JSONEncoder().encode(content).write(to: folder.appending(path: name), options: .atomic)
        }
    }
}
