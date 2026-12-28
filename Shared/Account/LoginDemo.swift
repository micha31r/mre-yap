import SwiftUI


/// Plays how Yap is used, like the website's home page: someone speaks, and the text is
/// there.
struct LoginDemo: View {
    private enum Phase {
        case idle
        case listening
        case working
        case written
    }

    // The gap is around the parts and between them. With less than the least height,
    // everything is drawn smaller.
    #if os(macOS)
    private static let gap: CGFloat = 24
    private static let leastHeight: CGFloat = 400
    private static let cornerRadius: CGFloat = 24
    private static let speechLines = 1
    private static let speechWidth: CGFloat = 640
    #else
    private static let gap: CGFloat = 20
    private static let leastHeight: CGFloat = 430
    private static let cornerRadius: CGFloat = 32
    private static let speechLines = 2
    private static let speechWidth: CGFloat = 320
    #endif

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var scene = DemoScene.chat
    @State private var phase = Phase.idle
    @State private var wordCount = 0

    var body: some View {
        GeometryReader { space in
            let scale = min(space.size.height / Self.leastHeight, 1)

            VStack(spacing: Self.gap) {
                DemoWindow(scene: scene, isWritten: phase == .written)
                speech
                    .opacity(phase == .idle ? 0 : 1)
                DemoPill(isListening: phase == .listening, isWorking: phase == .working)
                #if os(macOS)
                    .overlay(alignment: .leading) {
                        DemoKey(isPressed: phase == .listening)
                            .offset(x: -48)
                    }
                #endif
            }
            .padding(Self.gap)
            .frame(width: space.size.width / scale, height: space.size.height / scale)
            .scaleEffect(scale)
            .frame(width: space.size.width, height: space.size.height)
            .background {
                Image(.loginBackdrop)
                    .resizable()
                    .scaledToFill()
                    .colorMultiply(Color(white: colorScheme == .dark ? 0.75 : 1))
            }
        }
        .clipShape(.rect(cornerRadius: Self.cornerRadius))
        // Clipping only hides the rest of the backdrop, which would take the login button's clicks.
        .allowsHitTesting(false)
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
        .task {
            await play()
        }
    }

    private var speech: some View {
        Text(spokenWords)
            .font(.system(size: 13))
            .multilineTextAlignment(.center)
            .lineLimit(Self.speechLines, reservesSpace: true)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.black.opacity(0.6), in: .rect(cornerRadius: 14))
            .frame(maxWidth: Self.speechWidth)
    }

    // The words to come are there but clear, so that the others stay in their place.
    private var spokenWords: AttributedString {
        var spoken = AttributedString(scene.words.prefix(wordCount).joined(separator: " "))
        spoken.foregroundColor = .white
        var rest = AttributedString(" " + scene.words.dropFirst(wordCount).joined(separator: " "))
        rest.foregroundColor = .clear
        return spoken + rest
    }

    private func play() async {
        if reducesMotion {
            phase = .written
            return
        }

        while !Task.isCancelled {
            for next in DemoScene.allCases {
                scene = next
                wordCount = 0
                await show(.idle, seconds: 1)
                await show(.listening, seconds: 0)

                for _ in next.words {
                    wordCount += 1
                    try? await Task.sleep(for: .seconds(0.23))
                }

                await show(.listening, seconds: 0.5)
                await show(.working, seconds: 0.9)
                await show(.written, seconds: 3.5)
            }
        }
    }

    private func show(_ newPhase: Phase, seconds: Double) async {
        withAnimation(.snappy(duration: 0.25)) {
            phase = newPhase
        }
        try? await Task.sleep(for: .seconds(seconds))
    }
}


private enum DemoScene: CaseIterable {
    case chat
    case email
    case note

    var title: String {
        switch self {
        case .chat:
            "Priya"
        case .email:
            "New message"
        case .note:
            "Notes"
        }
    }

    var words: [Substring] {
        switch self {
        case .chat:
            "um yeah lets do two no wait three so uh see you there".split(separator: " ")
        case .email:
            "hi shivon the uh launch is now friday can you send the logo by wednesday thanks".split(separator: " ")
        case .note:
            "things to pack passports um chargers and uh a gift for mum".split(separator: " ")
        }
    }

    var written: String {
        switch self {
        case .chat:
            "Let’s do three. See you there!"
        case .email:
            "Hi Siobhán,\n\nThe launch is now Friday. Can you send the logo by Wednesday?\n\nThanks"
        case .note:
            "Things to pack:\n•  Passports\n•  Chargers\n•  A gift for Mum"
        }
    }
}


private struct DemoWindow: View {
    let scene: DemoScene
    let isWritten: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(scene.title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                #if os(macOS)
                .overlay(alignment: .leading) {
                    HStack(spacing: 8) {
                        ForEach(0..<3) { _ in
                            Circle()
                                .fill(Color.fill)
                                .frame(width: 12)
                        }
                    }
                    .padding(.leading, 16)
                }
                #endif
            Color.line
                .frame(height: 1)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .font(.system(size: 15))
        .foregroundStyle(Color.ink)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.card)
                .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch scene {
        case .chat:
            VStack(alignment: .leading, spacing: 8) {
                Spacer(minLength: 0)

                ForEach(["Coffee today?", "What time works for you?"], id: \.self) { message in
                    Text(message)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.fill, in: .rect(cornerRadius: 18))
                }

                DemoText(text: isWritten ? scene.written : "")
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(Capsule().strokeBorder(Color.line))
                    .padding(.top, 8)
            }
            .padding(14)
        case .email:
            VStack(alignment: .leading, spacing: 0) {
                makeEmailRow("To", "Siobhán Byrne")
                makeEmailRow("Subject", "New launch date")
                DemoText(text: isWritten ? scene.written : "")
                    .padding(.top, 12)
            }
            .padding(.horizontal, 16)
        case .note:
            VStack(alignment: .leading, spacing: 10) {
                Text("Lisbon")
                    .font(.system(size: 22, weight: .semibold))
                DemoText(text: isWritten ? scene.written : "")
                    .lineSpacing(5)
            }
            .padding(20)
        }
    }

    private func makeEmailRow(_ name: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(name)
                .foregroundStyle(Color.faded)
            Text(value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 36)
        .overlay(alignment: .bottom) {
            Color.line
                .frame(height: 1)
        }
    }
}


/// The text in front of a blinking cursor.
private struct DemoText: View {
    let text: String

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.55)) { timeline in
            let isLit = Int(timeline.date.timeIntervalSinceReferenceDate / 0.55).isMultiple(of: 2)

            Text("\(text)\(Text("|").foregroundStyle(isLit ? Color.brand : .clear))")
                .id(text)
                .transition(.opacity)
        }
    }
}


/// The widget of the Mac app, which is always dark.
private struct DemoPill: View {
    let isListening: Bool
    let isWorking: Bool

    private static let levels = [0.35, 0.6, 0.45, 0.9, 0.7, 0.5, 1, 0.8, 0.45, 0.9, 0.6, 0.75, 0.4, 0.55, 0.3]

    var body: some View {
        Capsule()
            .fill(Color(white: 0.15))
            .frame(width: 104, height: 36)
            .background {
                Capsule()
                    .fill(.white.opacity(0.25))
                    .padding(-1)
            }
            .overlay {
                TimelineView(.animation(paused: !isListening && !isWorking)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate

                    HStack(spacing: 3) {
                        ForEach(Self.levels.indices, id: \.self) { index in
                            let wave = abs(sin(time * 5 + Double(index) * 1.8))

                            Capsule()
                                .fill(Color(white: 0.83))
                                .frame(width: 2, height: isListening ? 20 * Self.levels[index] * (0.15 + 0.85 * wave) : 2)
                                .opacity(isListening ? 1 : isWorking ? 0.25 + 0.75 * wave : 0.5)
                        }
                    }
                }
            }
            .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
    }
}


#if os(macOS)
/// The hotkey, which is held while speaking.
private struct DemoKey: View {
    let isPressed: Bool

    var body: some View {
        Text("fn")
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.ink)
            .padding(6)
            .frame(width: 36, height: 36, alignment: .bottomLeading)
            .background(Color.key, in: .rect(cornerRadius: 8))
            .brightness(isPressed ? -0.1 : 0)
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.faded)
                    .offset(y: isPressed ? 0 : 3)
            }
            .offset(y: isPressed ? 2 : 0)
    }
}
#endif
