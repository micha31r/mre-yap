import Foundation
import Testing
@testable import Yap


struct WidgetSideTests {
    // A second screen, to the left of the main one.
    private let area = CGRect(x: -1600, y: 100, width: 1600, height: 900)

    @Test func theNearestSideIsFoundFromAnyPoint() {
        #expect(WidgetSide.findNearest(to: CGPoint(x: -800, y: 960), in: area) == .top)
        #expect(WidgetSide.findNearest(to: CGPoint(x: -700, y: 300), in: area) == .bottom)
        #expect(WidgetSide.findNearest(to: CGPoint(x: -1500, y: 500), in: area) == .left)
        #expect(WidgetSide.findNearest(to: CGPoint(x: -200, y: 700), in: area) == .right)
    }

    @Test func theWidgetGrowsAwayFromItsSide() {
        let small = CGSize(width: 20, height: 40)
        let large = CGSize(width: 320, height: 120)

        for size in [small, large] {
            #expect(WidgetSide.top.place(size, in: area).maxY == 992)
            #expect(WidgetSide.bottom.place(size, in: area).minY == 108)
            #expect(WidgetSide.left.place(size, in: area).minX == -1592)
            #expect(WidgetSide.right.place(size, in: area).maxX == -8)
        }

        #expect(WidgetSide.top.place(large, in: area).midX == area.midX)
        #expect(WidgetSide.left.place(large, in: area).midY == area.midY)
    }
}
