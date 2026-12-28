import SwiftUI


/// The logo: slices that fall through a sphere. Each one only falls to where the next
/// one was and starts again, which looks the same as falling all the way.
struct Orb: View {
    var isMoving = false

    private static let sliceCount = 5
    private static let stepDuration = 1.6

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        TimelineView(.animation(paused: isStill)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let step = isStill ? 0.5 : time.truncatingRemainder(dividingBy: Self.stepDuration) / Self.stepDuration

            // No Canvas, which iOS stops drawing in a keyboard once the phone was locked.
            ZStack {
                ForEach((0..<Self.sliceCount).reversed(), id: \.self) { index in
                    let fallen = (Double(index) + step) / Double(Self.sliceCount)

                    Slice(fallen: fallen)
                        .opacity(1 - 0.9 * fallen)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var isStill: Bool {
        !isMoving || reducesMotion
    }
}


private nonisolated struct Slice: Shape {
    // The height of a slice over its width.
    private static let tilt = 0.347

    // From 0 at the top of the sphere to 1 at the bottom.
    let fallen: Double

    func path(in rect: CGRect) -> Path {
        let height = 1 - 2 * fallen

        // The highest and lowest slices reach a little past the sphere.
        let diameter = rect.width / (1 + Self.tilt * Self.tilt).squareRoot()
        let width = diameter * (1 - height * height).squareRoot()

        return Path(ellipseIn: CGRect(
            x: rect.midX - width / 2,
            y: rect.midY - (height * diameter + width * Self.tilt) / 2,
            width: width,
            height: width * Self.tilt
        ))
    }
}


/// The logo with the name, as on the pages before the app itself.
struct AppName: View {
    var body: some View {
        HStack(spacing: 8) {
            Orb(isMoving: true)
                .frame(width: 28)
            Text("Yap")
                .font(.title3.weight(.semibold))
        }
    }
}
