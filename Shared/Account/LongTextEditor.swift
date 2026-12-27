import SwiftUI


#if os(macOS)
struct LongTextEditor: View {
    @Binding var text: String
    var isMonospaced = false

    var body: some View {
        TextEditor(text: $text)
            // Without a font, the Mac takes another one, with a small cursor.
            .font(isMonospaced ? .body.monospaced() : .body)
            .autocorrectionDisabled(!isMonospaced)
            .scrollContentBackground(.hidden)
            // TextEditor itself leaves 5 points.
            .padding(.horizontal, 16 - 5)
            .padding(.vertical, 16)
    }
}
#else
/// TextEditor guesses the height of the lines that it has not drawn yet. After typing, it can
/// then no longer be scrolled to its end.
struct LongTextEditor: UIViewRepresentable {
    @Binding var text: String
    var isMonospaced = false

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(usingTextLayoutManager: false)
        view.layoutManager.allowsNonContiguousLayout = false
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textColor = UIColor(Color.ink)
        view.tintColor = UIColor(Color.ink)
        view.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.font = isMonospaced
            ? UIFontMetrics(forTextStyle: .body).scaledFont(for: .monospacedSystemFont(ofSize: 17, weight: .regular))
            : .preferredFont(forTextStyle: .body)
        view.autocorrectionType = isMonospaced ? .default : .no
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.text = $text

        // Setting the text moves the cursor to its end.
        if view.text != text {
            view.text = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textViewDidChange(_ view: UITextView) {
            text.wrappedValue = view.text
        }
    }
}
#endif
