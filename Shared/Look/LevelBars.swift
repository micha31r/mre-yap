import SwiftUI


/// How loud the voice was in the last moments, oldest first.
struct LevelBars: View {
    static let emptyLevels = [Float](repeating: 0, count: 12)

    private nonisolated static let height: CGFloat = 20

    let levels: [Float]

    var body: some View {
        HStack(spacing: 4) {
            // SwiftUI can draw an animation outside the main thread.
            ForEach(levels.indices, id: \.self) { @Sendable [levels] index in
                Capsule()
                    .frame(width: 2, height: Self.height * (0.1 + 0.9 * CGFloat(levels[index])))
            }
        }
        .frame(height: Self.height)
        .animation(.linear(duration: 0.08), value: levels)
        .accessibilityHidden(true)
    }
}
