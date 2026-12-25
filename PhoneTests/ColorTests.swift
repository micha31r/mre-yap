import SwiftUI
import Testing
@testable import Yap


struct ColorTests {
    // SwiftUI looks up the color of a running timer outside the main thread.
    @Test func colorsWorkOutsideTheMainThread() async {
        let color = await Task.detached {
            UIColor(Color.page).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        }.value
        #expect(color.cgColor.components?.first.map { ($0 * 255).rounded() } == 28)
    }
}
