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
        case fullAccessMissing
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

    /// Whether the keyboard is turned on in Settings, and has been open with full access. iOS
    /// does not tell an app about the access of its keyboard.
    var isKeyboardOn: Bool {
        isKeyboardAdded != false && exists("full-access")
    }

    /// Nil without the list of iOS, which Apple does not document.
    var isKeyboardAdded: Bool? {
        keyboards.map { $0.contains(keyboard) }
    }

    /// The place of Yap's keyboard among the ones that are turned on.
    var keyboardPosition: Int? {
        keyboards?.firstIndex(of: keyboard)
    }

    private var keyboards: [String]? {
        UserDefaults.standard.stringArray(forKey: "AppleKeyboards")
    }

    private var keyboard: String {
        "\(Bundle.main.bundleIdentifier ?? "").keyboard"
    }

    func setFullAccess(_ hasFullAccess: Bool) {
        mark("full-access", hasFullAccess)
    }

    /// Whether the keys vibrate. iOS does not tell whether those of its own keyboard do.
    var isVibrating: Bool {
        !exists("vibration-off")
    }

    func setVibrating(_ isVibrating: Bool) {
        mark("vibration-off", !isVibrating)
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

    private func exists(_ name: String) -> Bool {
        folder.map { FileManager.default.fileExists(atPath: $0.appending(path: name).path()) } ?? false
    }

    private func mark(_ name: String, _ isOn: Bool) {
        if !isOn {
            remove(name)
        } else if let folder {
            try? Data().write(to: folder.appending(path: name))
        }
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
