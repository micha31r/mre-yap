import Foundation
import Observation


@Observable
final class Preferences {
    static let defaultServer = URL(string: "https://api.yap.mre.to")!
    static let website = URL(string: "https://yap.mre.to")!

    // The service refuses a request with more or longer terms than these.
    static let mostTerms = 500
    nonisolated static let longestTerm = 100

    // Leaves room for the names and terms in the knowledge.
    static let mostContacts = 400

    // The knowledge goes along with every dictation and counts towards the daily limit.
    static let longestKnowledge = 10_000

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

    var icon: AppIcon {
        didSet {
            defaults.set(icon.rawValue, forKey: "icon")
        }
    }

    var widgetSide: WidgetSide {
        didSet {
            defaults.set(widgetSide.rawValue, forKey: "widgetSide")
        }
    }
    #endif

    // The last account that logged in, also after its session has ended.
    var accountID: String? {
        didSet {
            defaults.set(accountID, forKey: "accountID")
        }
    }

    #if os(iOS)
    // The version of the DataAgreement that the account has signed.
    var signedVersion: String? {
        didSet {
            defaults.set(signedVersion, forKey: "signedVersion")
        }
    }

    // Whether the statistics have the keyboard.
    var hasCountedKeyboard: Bool {
        didSet {
            defaults.set(hasCountedKeyboard, forKey: "hasCountedKeyboard")
        }
    }
    #endif

    // See UsageStatistics.
    var sharesStatistics: Bool {
        didSet {
            defaults.set(sharesStatistics, forKey: "sharesStatistics")
        }
    }

    var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: "theme")
        }
    }

    var usesNearbyText: Bool {
        didSet {
            defaults.set(usesNearbyText, forKey: "usesNearbyText")
        }
    }

    var knowledge: String {
        didSet {
            defaults.set(knowledge, forKey: "knowledge")
        }
    }

    // What the account's knowledge was when it last left or reached this device.
    var syncedKnowledge: String {
        didSet {
            defaults.set(syncedKnowledge, forKey: "syncedKnowledge")
        }
    }

    var contactNames: [String] {
        didSet {
            defaults.set(contactNames, forKey: "contactNames")
        }
    }

    var server: URL {
        didSet {
            defaults.set(server.absoluteString, forKey: "server")
        }
    }

    private let defaults: UserDefaults

    // The first ones matter most, because only they fit into the speech model's request.
    var vocabulary: [String] {
        Array((Self.readTerms(knowledge) + contactNames).prefix(Self.mostTerms))
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        #if os(macOS)
        let savedHotkey = defaults.data(forKey: "hotkey").flatMap { data in
            try? JSONDecoder().decode(Hotkey.self, from: data)
        }
        hotkey = savedHotkey ?? .fn
        microphoneID = defaults.string(forKey: "microphoneID")
        icon = defaults.string(forKey: "icon").flatMap(AppIcon.init) ?? .standard
        widgetSide = defaults.string(forKey: "widgetSide").flatMap(WidgetSide.init) ?? .bottom
        #else
        signedVersion = defaults.string(forKey: "signedVersion")
        hasCountedKeyboard = defaults.bool(forKey: "hasCountedKeyboard")
        #endif
        accountID = defaults.string(forKey: "accountID")
        sharesStatistics = defaults.object(forKey: "sharesStatistics") as? Bool ?? true
        theme = defaults.string(forKey: "theme").flatMap(AppTheme.init) ?? .system
        usesNearbyText = defaults.object(forKey: "usesNearbyText") as? Bool ?? true
        knowledge = defaults.string(forKey: "knowledge") ?? defaults.string(forKey: "vocabularyText") ?? ""
        syncedKnowledge = defaults.string(forKey: "syncedKnowledge") ?? ""
        contactNames = defaults.stringArray(forKey: "contactNames") ?? []
        server = defaults.string(forKey: "server").flatMap(URL.init) ?? Self.defaultServer
    }

    func deletePersonalData() {
        accountID = nil
        knowledge = ""
        syncedKnowledge = ""
        contactNames = []

        // Where an older version kept the knowledge.
        defaults.removeObject(forKey: "vocabularyText")
    }

    /// Finds the names and terms in the knowledge, which are the parts of a few words.
    static func readTerms(_ knowledge: String) -> [String] {
        knowledge
            .split { $0.isNewline || $0 == "," }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { term in
                let wordCount = term.split(separator: " ").count
                return (1...4).contains(wordCount) && term.unicodeScalars.count <= longestTerm
            }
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
