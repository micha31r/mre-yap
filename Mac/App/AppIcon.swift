import AppKit


/// The icons in Mac/Icons to choose from.
enum AppIcon: String, CaseIterable {
    case standard = "AppIcon"
    case dark = "DarkIcon"
    case pink = "PinkIcon"

    var name: String {
        switch self {
        case .standard:
            "Default"
        case .dark:
            "Dark"
        case .pink:
            "Pink"
        }
    }

    var image: NSImage? {
        NSImage(named: rawValue)
    }

    func apply() {
        // Without an image, the Dock draws the app's own icon in the Mac's icon style.
        NSApplication.shared.applicationIconImage = self == .standard ? nil : image
    }
}
