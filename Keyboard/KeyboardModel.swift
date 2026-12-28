import Observation
import UIKit


/// What the keyboard shows and does. For a dictation, the app records and writes the text,
/// because iOS gives a keyboard no microphone.
@Observable
final class KeyboardModel {
    private(set) var status: KeyboardLink.Status?
    private(set) var levels = LevelTrack()
    private(set) var hasFullAccess = false
    private(set) var needsGlobe = false

    @ObservationIgnored weak var controller: KeyboardController?

    let typing = Typing()
    let emoji = EmojiPicker()

    private let link = KeyboardLink()

    @ObservationIgnored private var isVibrating = false
    @ObservationIgnored private lazy var vibration = controller.map {
        UIImpactFeedbackGenerator(style: .light, view: $0.view)
    }

    // The text box that the person has finished talking in. The text goes straight into it.
    @ObservationIgnored private var expectingBox: UUID?

    init() {
        link.observe(.statusChanged) { [weak self] in
            self?.readStatus()
        }
    }

    func appear() {
        hasFullAccess = controller?.hasFullAccess ?? false
        needsGlobe = controller?.needsInputModeSwitchKey ?? false
        typing.document = controller?.textDocumentProxy
        readDocument()
        emoji.stopSearch()

        if typing.keySet == .emoji {
            typing.press(.keys(.letters))
        }

        isVibrating = link.isVibrating && hasFullAccess

        if isVibrating {
            vibration?.prepare()
        }

        tellFullAccess()
        readStatus()
    }

    /// Looks at the text box again, which may be another one.
    func readDocument() {
        typing.readDocument()

        // Another box brings its own keys, and what they type is not for the search.
        if typing.keySet != .emoji {
            emoji.stopSearch()
        }
    }

    func disappear() {
        expectingBox = nil
    }

    func talk() {
        readStatus()

        if status == nil {
            controller?.open(KeyboardLink.dictationURL)
        } else {
            link.send(.start)
        }
    }

    func finish() {
        if let controller {
            link.write(controller.readContext())
            expectingBox = controller.textDocumentProxy.boxID
        }

        link.send(.finish)
    }

    func cancel() {
        link.send(.cancel)
    }

    func tryAgain() {
        expectingBox = controller?.textDocumentProxy.boxID
        link.send(.tryAgain)
    }

    func insertText() {
        guard case .text(let text) = status?.phase, let controller else {
            return
        }

        let context = controller.readContext()
        controller.textDocumentProxy.insertText(
            TextSpacing.addSpaces(to: text, before: context.textBeforeCursor, after: context.textAfterCursor)
        )
        readDocument()
        dismissText()
    }

    func dismissText() {
        expectingBox = nil

        // The app may no longer run, and then cannot remove the text.
        link.clear()
        link.send(.textReceived)
    }

    func press(_ key: Key) {
        if key == .nextKeyboard {
            controller?.advanceToNextInputMode()
        } else if emoji.query != nil {
            emoji.press(key)
        } else {
            if key == .keys(.emoji) {
                emoji.open()
            }

            typing.press(key)
        }
    }

    /// What a key does under the finger, as far as it is on.
    func click() {
        UIDevice.current.playInputClick()

        if isVibrating {
            vibration?.impactOccurred()
            vibration?.prepare()
        }
    }

    /// Writes an emoji, or the given skin tone of it.
    func pick(_ emoji: Emoji, as tone: String? = nil) {
        let text = tone ?? self.emoji.applyTone(to: emoji)
        click()
        typing.insertEmoji(text)
        self.emoji.remember(text, of: emoji)
    }

    /// Asks the app whether it is still open. When it is not, its last status gets old.
    func checkApp() {
        if status?.isCurrent == false {
            readStatus()
        }

        // An app that slept until now may only just hear of an earlier time without it.
        tellFullAccess()
        link.send(.statusWanted)
    }

    private func tellFullAccess() {
        if hasFullAccess {
            link.setFullAccess(true)
        } else {
            // It cannot open the folder, so the app has to do this.
            link.send(.fullAccessMissing)
        }
    }

    private func readStatus() {
        status = link.readStatus()

        if status?.isCurrent == false {
            status = nil
            link.clear()
        }

        if let status, case .listening = status.phase {
            levels.add(status.levels)
        } else {
            levels = LevelTrack()
        }

        if status?.isText == true,
           let expectingBox,
           expectingBox == controller?.textDocumentProxy.boxID {
            insertText()
        }
    }
}
