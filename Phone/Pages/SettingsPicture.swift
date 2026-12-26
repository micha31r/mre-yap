import SwiftUI


/// Walks through the two screens of the Settings app that turn the keyboard on.
struct SettingsPicture: View {
    private enum Step: Int, CaseIterable {
        case start
        case touchKeyboards
        case keyboards
        case touchYap
        case yap
        case touchFullAccess
        case fullAccess

        var duration: Duration {
            switch self {
            case .touchKeyboards, .touchYap, .touchFullAccess:
                .seconds(0.5)
            case .start, .keyboards, .yap:
                .seconds(1)
            case .fullAccess:
                .seconds(2.5)
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var step = Step.start

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

        ZStack {
            appScreen

            if hasReached(.keyboards) {
                keyboardsScreen
                    .transition(.move(edge: .trailing))
            }
        }
        .frame(height: 268)
        .dynamicTypeSize(.large)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.line))
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("Open Keyboards, then turn on Yap and Allow Full Access.")
        .task {
            if reducesMotion {
                step = .fullAccess
                return
            }

            while !Task.isCancelled {
                for next in Step.allCases {
                    withAnimation(.snappy) {
                        step = next
                    }
                    try? await Task.sleep(for: next.duration)
                }
            }
        }
    }

    private var appScreen: some View {
        SettingsScreen(title: "Yap") {
            Text("Allow Yap to Access")
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.leading, 18)
                .padding(.bottom, -4)
            VStack(spacing: 0) {
                SettingsRow(title: "Microphone", icon: "mic.fill", color: .orange) {
                    Toggle("Microphone", isOn: .constant(true))
                }
                SettingsRow(title: "Mobile Data", icon: "antenna.radiowaves.left.and.right", color: .green) {
                    Toggle("Mobile Data", isOn: .constant(true))
                }
                SettingsRow(title: "Keyboards", icon: "keyboard.fill", color: .gray, hasLine: false) {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .touched(step == .touchKeyboards)
                }
                .background(Color.ink.opacity(step == .touchKeyboards ? 0.08 : 0))
            }
            .settingsCard()
        }
    }

    private var keyboardsScreen: some View {
        SettingsScreen(title: "Keyboards") {
            VStack(spacing: 0) {
                SettingsRow(title: "Yap", hasLine: hasReached(.yap)) {
                    Toggle("Yap", isOn: .constant(hasReached(.yap)))
                        .touched(step == .touchYap)
                }

                if hasReached(.yap) {
                    SettingsRow(title: "Allow Full Access", icon: "keyboard.fill", color: .gray, hasLine: false) {
                        Toggle("Allow Full Access", isOn: .constant(hasReached(.fullAccess)))
                            .touched(step == .touchFullAccess)
                    }
                }
            }
            .settingsCard()
        }
    }

    private func hasReached(_ other: Step) -> Bool {
        step.rawValue >= other.rawValue
    }
}


private struct SettingsScreen<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .overlay(alignment: .leading) {
                    Image(systemName: "chevron.left")
                        .font(.title3.weight(.medium))
                        .frame(width: 40, height: 40)
                        .background(Color(.secondarySystemGroupedBackground), in: .circle)
                        .overlay(Circle().strokeBorder(Color.line))
                }
                .padding(.bottom, 4)
            content
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.systemGroupedBackground))
    }
}


private struct SettingsRow<Control: View>: View {
    let title: String
    var icon: String?
    var color = Color.gray
    var hasLine = true
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 14) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(color.gradient, in: .rect(cornerRadius: 7))
            }

            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
            control
                .labelsHidden()
                .tint(.green)
        }
        .frame(height: 50)
        .overlay(alignment: .bottom) {
            if hasLine {
                Color.line
                    .frame(height: 1)
                    .padding(.leading, icon == nil ? 0 : 42)
            }
        }
        .padding(.horizontal, 16)
    }
}


private extension View {
    func settingsCard() -> some View {
        self
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(.rect(cornerRadius: 24))
    }

    /// Shows where a finger touches the screen.
    func touched(_ isTouched: Bool) -> some View {
        overlay {
            Circle()
                .fill(Color.ink.opacity(0.25))
                .frame(width: 40, height: 40)
                .scaleEffect(isTouched ? 1 : 1.6)
                .opacity(isTouched ? 1 : 0)
        }
    }
}
