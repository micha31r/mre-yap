import SwiftUI
import UIKit


final class KeyboardController: UIInputViewController {
    private let model = KeyboardModel()
    private var height: NSLayoutConstraint?

    override func loadView() {
        view = ClickingInputView(frame: .zero, inputViewStyle: .keyboard)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        model.controller = self

        // Asks iOS not to add its own microphone.
        hasDictationKey = true

        let host = UIHostingController(rootView: KeyboardView(model: model))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let height = host.view.heightAnchor.constraint(equalToConstant: 0)
        self.height = height

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])

        Task { [weak self] in
            let vocabulary = await Task.detached { Vocabulary(bundle: .main) }.value
            self?.model.typing.vocabulary = vocabulary
        }

        Task { [weak self] in
            guard let lexicon = await self?.requestSupplementaryLexicon() else {
                return
            }

            let entries = lexicon.entries.map { ($0.userInput.lowercased(), $0.documentText) }
            self?.model.typing.speller.lexicon = Dictionary(entries) { first, _ in first }
        }
    }

    // UIKit calls this again when something changes that it reads from the model or the traits.
    override func updateProperties() {
        super.updateProperties()
        let rowHeight: CGFloat = traitCollection.verticalSizeClass == .compact ? 38 : 54
        let resultsHeight = model.emoji.query == nil ? 0 : KeyboardView.resultsHeight
        height?.constant = KeyboardView.barHeight + resultsHeight + 4 * rowHeight
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.appear()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        // The gestures of iOS hold back touches at the edge of the screen, such as on "a".
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.disappear()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        model.readDocument()

        // Right after a move to another box, iOS still gives the settings of the last one.
        Task {
            try? await Task.sleep(for: .seconds(0.1))
            model.readDocument()
        }
    }

    func readContext() -> CorrectionContext {
        CorrectionContext(
            textBeforeCursor: textDocumentProxy.documentContextBeforeInput ?? "",
            selectedText: textDocumentProxy.selectedText ?? "",
            textAfterCursor: textDocumentProxy.documentContextAfterInput ?? ""
        )
    }

    // Apple's engineers give this as the way for a keyboard to open its own app.
    func open(_ url: URL) {
        var responder: UIResponder? = self

        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url)
                return
            }

            responder = current.next
        }
    }
}


/// Lets the keys click, if clicks are on in Settings.
private final class ClickingInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool {
        true
    }
}
