import AppKit
import SwiftUI


/// Shows where the widget can rest while the person drags it.
final class PlacesPanel: OverlayPanel {
    private let view = NSHostingView(rootView: PlacesView(area: .zero, nearestSide: .bottom))

    override init() {
        super.init()
        ignoresMouseEvents = true
        view.sizingOptions = []
        contentView = view
    }

    func show(in area: CGRect, nearestSide: WidgetSide) {
        view.rootView = PlacesView(area: area, nearestSide: nearestSide)
        setFrame(area, display: true)
    }
}


private struct PlacesView: View {
    let area: CGRect
    let nearestSide: WidgetSide

    var body: some View {
        ZStack {
            ForEach(WidgetSide.allCases, id: \.self) { side in
                let isNearest = side == nearestSide
                let place = side.place(side.idleSize, in: CGRect(origin: .zero, size: area.size))

                Capsule()
                    .fill(.black.opacity(isNearest ? 0.7 : 0.3))
                    .strokeBorder(.white.opacity(isNearest ? 0.9 : 0.4))
                    .frame(width: place.width, height: place.height)
                    // SwiftUI counts from the top, and AppKit from the bottom.
                    .position(x: place.midX, y: area.height - place.midY)
            }
        }
        .animation(.easeOut(duration: 0.15), value: nearestSide)
    }
}
