import Foundation


/// The side of the screen that the widget rests on, always in its middle.
enum WidgetSide: String, CaseIterable {
    case top
    case bottom
    case left
    case right

    private static let margin: CGFloat = 8

    // How large the widget is while it waits.
    var idleSize: CGSize {
        switch self {
        case .top, .bottom:
            CGSize(width: 44, height: 10)
        case .left, .right:
            CGSize(width: 10, height: 32)
        }
    }

    /// The lines between opposite corners of the screen divide it between the sides.
    static func findNearest(to point: CGPoint, in area: CGRect) -> WidgetSide {
        let across = (point.x - area.midX) / area.width
        let up = (point.y - area.midY) / area.height

        if abs(across) > abs(up) {
            return across < 0 ? .left : .right
        } else {
            return up < 0 ? .bottom : .top
        }
    }

    func place(_ size: CGSize, in area: CGRect) -> CGRect {
        var origin = CGPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2)

        switch self {
        case .top:
            origin.y = area.maxY - Self.margin - size.height
        case .bottom:
            origin.y = area.minY + Self.margin
        case .left:
            origin.x = area.minX + Self.margin
        case .right:
            origin.x = area.maxX - Self.margin - size.width
        }

        return CGRect(origin: origin, size: size)
    }
}
