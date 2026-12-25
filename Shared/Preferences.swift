import Foundation
import Observation


@Observable
final class Preferences {
    static let defaultServer = URL(string: "https://api.yap.mre.to")!

    #if os(macOS)
    var hotkey: Hotkey {
        didSet {
            defaults.set(try? JSONEncoder().encode(hotkey), forKey: "hotkey")
        }
    }

    // Nil uses the system's default microphone.
    var microphoneID: String? {
        didSet {
            defaults.set(microphoneID, forKey: "microphoneID")
        }
    }

    var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: "theme")
        }
    }

    var icon: AppIcon {
        didSet {
            defaults.set(icon.rawValue, forKey: "icon")
        }
    }
    #endif

    var usesNearbyText: Bool {
        didSet {
            defaults.set(usesNearbyText, forKey: "usesNearbyText")
        }
    }

    // One name or term on each line.
    var vocabularyText: String {
        didSet {
            defaults.set(vocabularyText, forKey: "vocabularyText")
        }
    }

    var server: URL {
        didSet {
            defaults.set(server.absoluteString, forKey: "server")
        }
    }

    private let defaults: UserDefaults

    var vocabulary: [String] {
        Self.readTerms(vocabularyText)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        #if os(macOS)
        let savedHotkey = defaults.data(forKey: "hotkey").flatMap { data in
            try? JSONDecoder().decode(Hotkey.self, from: data)
        }
        hotkey = savedHotkey ?? .fn
        microphoneID = defaults.string(forKey: "microphoneID")
        theme = defaults.string(forKey: "theme").flatMap(AppTheme.init) ?? .system
        icon = defaults.string(forKey: "icon").flatMap(AppIcon.init) ?? .standard
        #endif
        usesNearbyText = defaults.object(forKey: "usesNearbyText") as? Bool ?? true
        vocabularyText = defaults.string(forKey: "vocabularyText") ?? ""
        server = defaults.string(forKey: "server").flatMap(URL.init) ?? Self.defaultServer
    }

    // The service refuses a request with more or longer terms than these.
    static func readTerms(_ text: String) -> [String] {
        let terms = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.unicodeScalars.count <= 100 }
        return Array(terms.prefix(500))
    }

    /// Returns nil unless the address keeps the session token private on its way.
    static func readServer(_ text: String) -> URL? {
        let address = text.trimmingCharacters(in: .whitespaces)
        let addressWithScheme = address.contains("://") ? address : "https://\(address)"

        guard
            let components = URLComponents(string: addressWithScheme),
            let host = components.host,
            !host.isEmpty
        else {
            return nil
        }

        let isLocal = ["localhost", "127.0.0.1"].contains(host)

        guard components.scheme == "https" || (components.scheme == "http" && isLocal) else {
            return nil
        }

        var origin = URLComponents()
        origin.scheme = components.scheme
        origin.host = host
        origin.port = components.port
        return origin.url
    }
}
