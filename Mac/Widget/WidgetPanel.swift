import AppKit
import SwiftUI


/// Whether the person is dragging the widget.
@Observable
final class WidgetDrag {
    fileprivate(set) var isActive = false
}


/// Holds the widget, which the person can drag to another side of the screen.
final class WidgetPanel: OverlayPanel {
    // A press that moves less than this is a click.
    private static let shortestDrag: CGFloat = 4

    private static let settlingTime: TimeInterval = 0.25

    private let preferences: Preferences
    private let dragState = WidgetDrag()

    // Nil until the widget moves to the screen that the person is working on.
    private var restingScreen: NSScreen?

    // The start of a click or a drag.
    private var press: NSEvent?

    // Only there during a drag.
    private var places: PlacesPanel?

    private var isSettling = false

    init(controller: DictationController, preferences: Preferences, openWindow: @escaping () -> Void) {
        self.preferences = preferences
        super.init()

        let widget = WidgetView(
            controller: controller,
            preferences: preferences,
            drag: dragState,
            openWindow: openWindow
        )
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: \.size) { [weak self] size in
                self?.place(size)
            }
        contentView = WidgetHostingView(rootView: widget)

        if let contentView {
            place(contentView.fittingSize)
        }
    }

    func moveToActiveScreen() {
        restingScreen = NSScreen.main
        place(frame.size)
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            // The buttons get it when it turns out to be a click, and never hear of a drag.
            press = event
        case .leftMouseDragged:
            if let press {
                drag(from: press)
            }
        case .leftMouseUp:
            guard let press else {
                super.sendEvent(event)
                return
            }

            self.press = nil

            if places == nil {
                // Comes back here after the buttons have handled the press.
                NSApplication.shared.postEvent(event, atStart: true)
                super.sendEvent(press)
            } else {
                drop()
            }
        default:
            super.sendEvent(event)
        }
    }

    private func drag(from press: NSEvent) {
        let pointer = NSEvent.mouseLocation
        let origin = CGPoint(x: pointer.x - press.locationInWindow.x, y: pointer.y - press.locationInWindow.y)

        if places == nil {
            if hypot(origin.x - frame.minX, origin.y - frame.minY) < Self.shortestDrag {
                return
            }

            // Keeps the size that the person took hold of, also when the pointer is faster.
            dragState.isActive = true
            places = PlacesPanel()
            places?.orderFrontRegardless()
            orderFrontRegardless()
        }

        setFrameOrigin(origin)
        restingScreen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? restingScreen

        if let area = (restingScreen ?? NSScreen.main)?.visibleFrame {
            places?.show(in: area, nearestSide: .findNearest(to: pointer, in: area))
        }
    }

    private func drop() {
        places?.orderOut(nil)
        places = nil

        if let area = (restingScreen ?? NSScreen.main)?.visibleFrame {
            preferences.widgetSide = .findNearest(to: NSEvent.mouseLocation, in: area)
        }

        isSettling = true
        dragState.isActive = false
        place(frame.size)

        Task {
            try? await Task.sleep(for: .seconds(Self.settlingTime))
            isSettling = false

            if let contentView {
                place(contentView.fittingSize)
            }
        }
    }

    private func place(_ size: CGSize) {
        guard let screen = restingScreen ?? NSScreen.main else {
            return
        }

        if places != nil {
            setContentSize(size)
            return
        }

        let place = preferences.widgetSide.place(size, in: screen.visibleFrame)

        if isSettling && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.settlingTime
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                animator().setFrame(place, display: true)
            }
        } else {
            setFrame(place, display: true)
        }
    }
}


private final class WidgetHostingView<Content: View>: NSHostingView<Content> {
    // The panel is never active, so the first click has to reach the buttons.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
