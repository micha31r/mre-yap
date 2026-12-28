import Foundation


/// Something that happened in the app, for the statistics. It never holds what the person
/// says or types.
nonisolated struct AppEvent: Encodable, Equatable, Sendable {
    enum Name: String, Encodable {
        case opened = "app.opened"
        case dictationFinished = "dictation.finished"
        case dictationCancelled = "dictation.cancelled"
        case dictationFailed = "dictation.failed"
        case keyboardTurnedOn = "keyboard.turned_on"
    }

    /// How a dictation was started.
    enum Source: String, Encodable {
        case button
        case keyboard
        case hotkey
        case handsFree = "hands_free"
    }

    /// Why a dictation failed.
    enum Problem: String, Encodable {
        case loggedOut = "logged_out"
        case microphoneFailed = "microphone_failed"
        case noMicrophone = "no_microphone"
        case noPermission = "no_permission"
        case noSpeech = "no_speech"
        case other
        case refused
        case unavailable

        init(_ error: Error) {
            self = switch error {
            case RecorderError.noMicrophone: .noMicrophone
            case RecorderError.microphoneFailed: .microphoneFailed
            case ServiceError.loggedOut: .loggedOut
            case ServiceError.refused: .refused
            case ServiceError.unavailable: .unavailable
            default: .other
            }
        }
    }

    let name: Name
    var source: Source?

    // From the end of the speech to the text.
    var waitingSeconds: Double?

    var problem: Problem?

    let platform = Device.platform.lowercased()
    let appVersion = Device.appVersion
    let systemVersion = Device.systemVersion
    let device = Device.model
}


nonisolated extension ContinuousClock.Instant {
    /// The seconds until now, to a hundredth.
    var secondsAgo: Double {
        (duration(to: .now) / .milliseconds(10)).rounded() / 100
    }
}


/// The device and the version of the app.
nonisolated enum Device {
    #if os(macOS)
    static let platform = "Mac"
    private static let modelKey = "hw.model"
    #else
    static let platform = "iPhone"
    private static let modelKey = "hw.machine"
    #endif

    static let appVersion = readInfo("CFBundleShortVersionString")
    static let build = readInfo("CFBundleVersion")

    // Such as iPhone18,1, which every device of that kind has.
    static let model = readModel()

    static var systemVersion: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    private static func readInfo(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
    }

    private static func readModel() -> String {
        var size = 0
        sysctlbyname(modelKey, nil, &size, nil, 0)
        var name = [UInt8](repeating: 0, count: size)
        sysctlbyname(modelKey, &name, &size, nil, 0)
        return String(decoding: name.prefix { $0 != 0 }, as: UTF8.self)
    }
}
