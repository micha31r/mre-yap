import SwiftUI


struct CopyButton: View {
    let text: String

    @State private var isCopied = false

    var body: some View {
        Button {
            copy()
            isCopied = true
        } label: {
            // A label in a list has a larger icon that is further away from the text.
            HStack(spacing: 6) {
                Image(systemName: isCopied ? "checkmark" : "square.on.square")
                    .imageScale(.small)
                Text(isCopied ? "Copied" : "Copy")
            }
        }
        .buttonStyle(.pill())
        .controlSize(.small)
        #if os(iOS)
        .font(.subheadline)
        #endif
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
