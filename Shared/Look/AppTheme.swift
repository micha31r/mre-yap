import SwiftUI


enum AppTheme: String, CaseIterable {
    case system
    case light
    case dark

    #if os(macOS)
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
    #else
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system:
            .unspecified
        case .light:
            .light
        case .dark:
            .dark
        }
    }
    #endif
}
