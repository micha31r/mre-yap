import AppKit


enum AppTheme: String, CaseIterable {
    case system
    case light
    case dark

    // Nil follows the Mac.
    var appearance: NSAppearance? {
        switch self {
        case .system:
            nil
        case .light:
            NSAppearance(named: .aqua)
        case .dark:
            NSAppearance(named: .darkAqua)
        }
    }
}
