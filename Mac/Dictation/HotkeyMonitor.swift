import AppKit
import os


/// Watches the keyboard in every app. The event tap runs on its own thread, because
/// a tap that waits for the main thread would delay all typing on the Mac.
nonisolated final class HotkeyMonitor: @unchecked Sendable {
    private struct State {
        var tracker: HotkeyTracker
        var tap: CFMachPort?
        var runLoop: CFRunLoop?
    }

    private let state: OSAllocatedUnfairLock<State>
    private let onAction: @MainActor @Sendable (HotkeyTracker.Action) -> Void

    init(hotkey: Hotkey, onAction: @escaping @MainActor @Sendable (HotkeyTracker.Action) -> Void) {
        let initialState = State(tracker: HotkeyTracker(hotkey: hotkey))
        state = OSAllocatedUnfairLock(uncheckedState: initialState)
        self.onAction = onAction
    }

    var isRunning: Bool {
        state.withLockUnchecked { $0.tap != nil }
    }

    func updateTracker(_ update: @Sendable (inout HotkeyTracker) -> Void) {
        state.withLockUnchecked { update(&$0.tracker) }
    }

    /// Does nothing until the person allows Accessibility.
    func start() {
        if isRunning {
            return
        }

        let eventTypes: [CGEventType] = [.keyDown, .keyUp, .flagsChanged]
        let eventMask = eventTypes.reduce(CGEventMask(0)) { mask, type in
            mask | (1 << CGEventMask(type.rawValue))
        }

        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: handleTapEvent,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )

        guard let tap else {
            return
        }

        state.withLockUnchecked { $0.tap = tap }

        let thread = Thread { [self] in
            runTap()
        }
        thread.name = "Hotkey"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Stops the tap. Call this when Accessibility is turned off, because a tap that
    /// macOS no longer trusts can block the keyboard.
    func stop() {
        let (tap, runLoop, action) = state.withLockUnchecked { state in
            let stopped = (state.tap, state.runLoop, state.tracker.release())
            state.tap = nil
            state.runLoop = nil
            return stopped
        }

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }

        if let runLoop {
            CFRunLoopStop(runLoop)
        }

        send(action)
    }

    private func runTap() {
        let runLoop = CFRunLoopGetCurrent()
        let tap = state.withLockUnchecked { state in
            state.runLoop = runLoop
            return state.tap
        }

        guard let tap else {
            return
        }

        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(runLoop, source, .commonModes)
        CFRunLoopRun()
    }

    /// Returns whether other apps should not receive the event.
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            restartTap()
            return false
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags
        let result = state.withLockUnchecked { state in
            state.tracker.handle(type: type, keyCode: keyCode, flags: flags)
        }

        send(result.action)
        return result.isSwallowed
    }

    // Events are missed while macOS has the tap disabled, including a release.
    private func restartTap() {
        let (tap, action) = state.withLockUnchecked { state in
            (state.tap, state.tracker.release())
        }

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }

        send(action)
    }

    // The main queue keeps a press before its release.
    private func send(_ action: HotkeyTracker.Action?) {
        guard let action else {
            return
        }

        DispatchQueue.main.async { [onAction] in
            onAction(action)
        }
    }
}


private nonisolated func handleTapEvent(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }

    let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()

    if monitor.handle(type: type, event: event) {
        return nil
    }

    return Unmanaged.passUnretained(event)
}
