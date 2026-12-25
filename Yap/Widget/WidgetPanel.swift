import AppKit
import SwiftUI


/// A small window above every app that never takes the keyboard focus.
final class WidgetPanel: NSPanel {
    private static let bottomMargin: CGFloat = 8

    init(controller: DictationController, preferences: Preferences, openWindow: @escaping () -> Void) {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let widget = WidgetView(controller: controller, preferences: preferences, openWindow: openWindow)
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: \.size) { [weak self] size in
                self?.place(size)
            }
        contentView = WidgetHostingView(rootView: widget)

        if let contentView {
            place(contentView.fittingSize)
        }
    }

    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }

    /// Moves the widget to the screen that the person is working on.
    func moveToActiveScreen() {
        place(frame.size)
    }

    private func place(_ size: CGSize) {
        guard let screen = NSScreen.main else {
            return
        }

        let area = screen.visibleFrame
        let origin = CGPoint(x: area.midX - size.width / 2, y: area.minY + Self.bottomMargin)
        setFrame(CGRect(origin: origin, size: size), display: true)
    }
}


private final class WidgetHostingView<Content: View>: NSHostingView<Content> {
    // The panel is never active, so the first click has to reach the buttons.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
