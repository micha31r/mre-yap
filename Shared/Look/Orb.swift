import SwiftUI


/// The logo: slices that fall through a sphere. Each one only falls to where the next
/// one was and starts again, which looks the same as falling all the way.
struct Orb: View {
    var isMoving = false

    private static let sliceCount = 5
    private static let stepDuration = 1.6

    // The height of a slice over its width.
    private static let tilt = 0.347

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        TimelineView(.animation(paused: isStill)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let step = isStill ? 0.5 : time.truncatingRemainder(dividingBy: Self.stepDuration) / Self.stepDuration

                for index in (0..<Self.sliceCount).reversed() {
                    drawSlice(fallen: (Double(index) + step) / Double(Self.sliceCount), in: context, size: size)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var isStill: Bool {
        !isMoving || reducesMotion
    }

    private func drawSlice(fallen: Double, in context: GraphicsContext, size: CGSize) {
        let height = 1 - 2 * fallen

        // The highest and lowest slices reach a little past the sphere.
        let diameter = size.width / (1 + Self.tilt * Self.tilt).squareRoot()
        let width = diameter * (1 - height * height).squareRoot()
        let slice = CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height * diameter - width * Self.tilt) / 2,
            width: width,
            height: width * Self.tilt
        )

        var context = context
        context.opacity = 0.55 + 0.45 * height
        context.fill(Path(ellipseIn: slice), with: .foreground)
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
