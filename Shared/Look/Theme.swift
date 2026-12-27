import SwiftUI


/// The colors of the websites. SwiftUI also looks them up outside the main thread.
nonisolated extension Color {
    static let page = Color(light: 0xF5F5F5, dark: 0x1C1C1C)
    static let card = Color(light: 0xFFFFFF, dark: 0x252525)
    static let key = Color(light: 0xFFFFFF, dark: 0x4A4A4A)
    static let fill = Color(light: 0xEBEBEC, dark: 0x373737)
    static let line = Color(light: 0xE4E4E7, dark: 0x3A3A3A)
    static let ink = Color(light: 0x18181B, dark: 0xEBEBEB)
    static let faded = Color(light: 0x71717A, dark: 0xA4A4A4)
    static let brand = Color(light: 0xD110C4, dark: 0xF856E8)
    static let onBrand = Color(light: 0xFFFFFF, dark: 0x161616)
    static let stop = Color(light: 0xFF383C, dark: 0xDB3B3E)
    static let danger = Color(light: 0xA43433, dark: 0xE6746D)

    private init(light: Int, dark: Int) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(Color(hex: isDark ? dark : light))
        })
        #else
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
        #endif
    }

    private init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}


struct PillButtonStyle: ButtonStyle {
    enum Look {
        case brand
        case ink
        case plain
        case key
        case quiet
        case danger
        case stop
    }

    let look: Look
    let width: CGFloat?
    let customHeight: CGFloat?

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .lineLimit(1)
            .padding(.horizontal, width == nil ? height * 0.44 : 0)
            .frame(width: width, height: height)
            .foregroundStyle(foreground)
            .background(background, in: .capsule)
            // A small button reacts to touches just outside it.
            .contentShape(Capsule().inset(by: controlSize == .small ? -6 : 0))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }

    private var height: CGFloat {
        #if os(macOS)
        customHeight ?? 32
        #else
        if let customHeight {
            return customHeight
        }

        return switch controlSize {
        case .small:
            32
        case .large:
            56
        default:
            44
        }
        #endif
    }

    private var foreground: Color {
        switch look {
        case .brand:
            .onBrand
        case .ink:
            .page
        case .plain, .key:
            .ink
        case .quiet:
            .faded
        case .danger:
            .danger
        case .stop:
            .white
        }
    }

    private var background: Color {
        switch look {
        case .brand:
            .brand
        case .ink:
            .ink
        case .plain:
            .fill
        case .key:
            .key
        case .quiet:
            .clear
        case .danger:
            .danger.opacity(0.15)
        case .stop:
            .stop
        }
    }
}


extension ButtonStyle where Self == PillButtonStyle {
    static func pill(
        _ look: PillButtonStyle.Look = .plain,
        width: CGFloat? = nil,
        height: CGFloat? = nil
    ) -> PillButtonStyle {
        PillButtonStyle(look: look, width: width, customHeight: height)
    }
}


extension View {
    func card(padding: CGFloat = 16) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: shape)
            .overlay(shape.strokeBorder(Color.line))
    }
}


struct ErrorText: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(Color.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
