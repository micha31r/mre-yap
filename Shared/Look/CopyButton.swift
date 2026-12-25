import SwiftUI


struct CopyButton: View {
    let text: String

    @State private var isCopied = false

    var body: some View {
        Button(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "square.on.square") {
            copy()
            isCopied = true
        }
        .buttonStyle(.pill())
        .sensoryFeedback(.success, trigger: isCopied) { _, isCopied in isCopied }
        .task(id: isCopied) {
            if isCopied, (try? await Task.sleep(for: .seconds(2))) != nil {
                isCopied = false
            }
        }
    }

    private func copy() {
        #if os(macOS)
        Paster.copy(text)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
