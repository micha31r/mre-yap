import SwiftUI


/// How loud the voice was in the last moments, oldest first.
struct LevelBars: View {
    static let emptyLevels = [Float](repeating: 0, count: 12)

    let levels: [Float]
    var height: CGFloat = 20

    var body: some View {
        HStack(spacing: height * 0.15) {
            // SwiftUI can draw an animation outside the main thread.
            ForEach(levels.indices, id: \.self) { @Sendable [levels, height] index in
                Capsule()
                    .frame(width: height * 0.15, height: height * (0.15 + 0.85 * CGFloat(levels[index])))
            }
        }
        .frame(height: height)
        .animation(.linear(duration: 0.08), value: levels)
        .accessibilityHidden(true)
    }
}
