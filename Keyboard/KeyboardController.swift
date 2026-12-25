import SwiftUI
import UIKit


final class KeyboardController: UIInputViewController {
    private let model = KeyboardModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        model.controller = self

        // Hides the microphone that iOS adds under a keyboard.
        hasDictationKey = true

        let host = UIHostingController(rootView: KeyboardView(model: model))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.heightAnchor.constraint(equalToConstant: 240),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.appear()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.disappear()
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
