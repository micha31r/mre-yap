import AppKit
import ApplicationServices


/// What has the keyboard focus in the app that the person is using.
nonisolated struct FocusedElement: @unchecked Sendable {
    enum Kind {
        case textBox
        case other

        // Some apps, such as many built with Electron, do not say what has the focus.
        case unknown
    }

    struct Surroundings: Equatable {
        var textBefore = ""
        var selectedText = ""
        var textAfter = ""
    }

    let processID: pid_t
    let appName: String
    let kind: Kind
    let element: AXUIElement?

    static let surroundingLength = 2_000

    // An app that is busy would otherwise hold up the text for several seconds.
    private static let timeoutSeconds: Float = 0.3

    @MainActor
    static func find() async -> FocusedElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }

        return await find(processID: app.processIdentifier, appName: app.localizedName ?? "")
    }

    @concurrent
    private static func find(processID: pid_t, appName: String) async -> FocusedElement {
        let app = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(app, timeoutSeconds)

        guard let element: AXUIElement = copyElement(app, kAXFocusedUIElementAttribute) else {
            return FocusedElement(processID: processID, appName: appName, kind: .unknown, element: nil)
        }

        AXUIElementSetMessagingTimeout(element, timeoutSeconds)
        return FocusedElement(
            processID: processID,
            appName: appName,
            kind: findKind(of: element),
            element: element
        )
    }

    func isSame(as other: FocusedElement) -> Bool {
        if processID != other.processID || kind != other.kind {
            return false
        }

        guard let element, let otherElement = other.element else {
            return element == nil && other.element == nil
        }

        return CFEqual(element, otherElement)
    }

    @concurrent
    func readSurroundings() async -> Surroundings {
        guard kind == .textBox, let element, let selection = Self.copySelection(element) else {
            return Surroundings()
        }

        let selectionEnd = selection.location + selection.length
        let start = max(0, selection.location - Self.surroundingLength)
        let totalLength: Int = Self.copyValue(element, kAXNumberOfCharactersAttribute) ?? selectionEnd
        let end = min(max(totalLength, selectionEnd), selectionEnd + Self.surroundingLength)
        let selectedText: String = Self.copyValue(element, kAXSelectedTextAttribute) ?? ""

        return Surroundings(
            textBefore: Self.copyText(element, from: start, to: selection.location),
            selectedText: String(selectedText.prefix(Self.surroundingLength)),
            textAfter: Self.copyText(element, from: selectionEnd, to: end)
        )
    }

    private static func findKind(of element: AXUIElement) -> Kind {
        let role: String? = copyValue(element, kAXRoleAttribute)
        let subrole: String? = copyValue(element, kAXSubroleAttribute)

        if subrole == kAXSecureTextFieldSubrole {
            return .other
        }

        switch role {
        case kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole:
            return .textBox
        case nil, kAXWindowRole, kAXApplicationRole, kAXUnknownRole:
            return .unknown
        case "AXWebArea", kAXStaticTextRole:
            return .other
        default:
            var canMoveCursor = DarwinBoolean(false)
            AXUIElementIsAttributeSettable(
                element,
                kAXSelectedTextRangeAttribute as CFString,
                &canMoveCursor
            )
            return canMoveCursor.boolValue ? .textBox : .other
        }
    }

    private static func copyValue<Value>(_ element: AXUIElement, _ attribute: String) -> Value? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value as? Value
    }

    private static func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)

        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }

        return (value as! AXUIElement)
    }

    private static func copySelection(_ element: AXUIElement) -> CFRange? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value)

        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        var range = CFRange()

        guard AXValueGetValue(value as! AXValue, .cfRange, &range), range.location >= 0 else {
            return nil
        }

        return range
    }

    private static func copyText(_ element: AXUIElement, from start: Int, to end: Int) -> String {
        if end <= start {
            return ""
        }

        var range = CFRange(location: start, length: end - start)

        guard let rangeValue = AXValueCreate(.cfRange, &range) else {
            return ""
        }

        var value: CFTypeRef?
        AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            rangeValue,
            &value
        )

        if let text = value as? String {
            return text
        }

        // Some apps only return the whole text.
        guard let wholeText: String = copyValue(element, kAXValueAttribute) else {
            return ""
        }

        let text = wholeText as NSString
        let safeRange = NSIntersectionRange(
            NSRange(location: start, length: end - start),
            NSRange(location: 0, length: text.length)
        )
        return text.substring(with: safeRange)
    }
}
