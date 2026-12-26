import SwiftUI


/// Shown when the keyboard has opened the app to record. The person goes back to the app
/// they were writing in and keeps talking.
struct ReturnPage: View {
    let dictation: PhoneDictation

    var body: some View {
        VStack(spacing: 32) {
            Spacer(minLength: 0)
            SwipePicture(levels: dictation.levels)
            VStack(spacing: 8) {
                Text("Swipe back to your app")
                    .font(.title2.weight(.semibold))
                Text("Keep talking, Yap is listening.")
                    .foregroundStyle(Color.faded)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            ListeningBar(dictation: dictation)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Color.ink)
        .background(Color.page)
    }
}


/// Plays the gesture of iOS that goes back to the last app: a swipe along the bottom edge.
private struct SwipePicture: View {
    let levels: LevelTrack

    private static let size = CGSize(width: 240, height: 272)

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isTouching = false

    // From 0, where Yap fills the screen, to 1, where the other app does.
    @State private var progress: CGFloat = 0
    @State private var round = 0

    var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 44, bottomTrailingRadius: 44, style: .continuous)
        let gap: CGFloat = 12

        HStack(spacing: gap) {
            OtherApp(levels: levels)
                .frame(width: Self.size.width)
                .clipShape(shape)
            Orb(isMoving: true)
                .frame(width: 64)
                .frame(width: Self.size.width, height: Self.size.height)
                .background(Color.card, in: shape)
        }
        .offset(x: (progress - 0.5) * (Self.size.width + gap))
        .id(round)
        .transition(.opacity)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color.line)
        .overlay(alignment: .bottom) {
            Capsule()
                .frame(width: 88, height: 4)
                .padding(.bottom, 8)
        }
        .clipShape(shape)
        .overlay(shape.stroke(Color.line, lineWidth: 2))
        .mask {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.4))
                .padding(-2)
        }
        .overlay(alignment: .bottom) {
            Circle()
                .fill(Color.ink.opacity(0.25))
                .frame(width: 44, height: 44)
                .scaleEffect(isTouching ? 1 : 1.6)
                .opacity(isTouching ? 1 : 0)
                .offset(x: (progress - 0.5) * 120, y: 12)
        }
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
        .task {
            await play()
        }
    }

    private func play() async {
        if reducesMotion {
            isTouching = true
            progress = 0.5
            return
        }

        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(0.6))
            withAnimation(.snappy(duration: 0.25)) {
                isTouching = true
            }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.smooth(duration: 0.8)) {
                progress = 1
            }
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeOut(duration: 0.25)) {
                isTouching = false
            }
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeInOut(duration: 0.4)) {
                round += 1
                progress = 0
            }
        }
    }
}


/// A chat with Yap's keyboard, which keeps listening.
private struct OtherApp: View {
    let levels: LevelTrack

    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Capsule()
                .fill(Color.fill)
                .frame(width: 128, height: 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            Capsule()
                .fill(Color.fill)
                .frame(width: 96, height: 28)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Capsule()
                .strokeBorder(Color.line, lineWidth: 1.5)
                .frame(height: 32)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.brand)
                        .frame(width: 2, height: 16)
                        .padding(.leading, 14)
                }
            LevelTrackBars(track: levels)
                .foregroundStyle(Color.faded)
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .overlay(alignment: .top) {
                    HStack {
                        Capsule()
                            .fill(Color.key)
                            .frame(width: 44, height: 20)
                        Spacer()
                        Image(systemName: "stop.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 20)
                            .background(Color.stop, in: .capsule)
                    }
                    .padding(8)
                }
                .background(Color.fill)
                .padding(.horizontal, -12)
        }
        .padding(.horizontal, 12)
        .background(Color.card)
    }
}
