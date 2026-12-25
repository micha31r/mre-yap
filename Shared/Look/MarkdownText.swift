import SwiftUI


/// Shows the Markdown that instructions use: headings, lists and paragraphs.
struct MarkdownText: View {
    let markdown: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(MarkdownBlock.read(markdown).enumerated()), id: \.offset) { _, block in
                switch block {
                case .heading(let text):
                    Text(format(text)).font(.headline)
                case .item(let marker, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(marker).foregroundStyle(Color.faded)
                        Text(format(text))
                    }
                case .paragraph(let text):
                    Text(format(text))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    private func format(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text)) ?? AttributedString(text)
    }
}


nonisolated enum MarkdownBlock: Equatable {
    case heading(String)
    case item(marker: String, String)
    case paragraph(String)

    static func read(_ markdown: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var isAfterBlankLine = true

        for line in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let text = line.trimmingCharacters(in: .whitespaces)

            defer {
                isAfterBlankLine = text.isEmpty
            }

            if text.isEmpty {
                continue
            }

            if let heading = text.wholeMatch(of: /#{1,6}\s+(.+)/) {
                blocks.append(.heading(String(heading.1)))
            } else if let item = text.wholeMatch(of: /[-*+]\s+(.+)/) {
                blocks.append(.item(marker: "•", String(item.1)))
            } else if let item = text.wholeMatch(of: /(\d+[.)])\s+(.+)/) {
                blocks.append(.item(marker: String(item.1), String(item.2)))
            } else if !isAfterBlankLine, let block = blocks.last?.appending(text) {
                blocks[blocks.count - 1] = block
            } else {
                blocks.append(.paragraph(text))
            }
        }

        return blocks
    }

    /// Continues the text on the next line. Returns nil for a heading, which is one line.
    private func appending(_ line: String) -> MarkdownBlock? {
        switch self {
        case .heading:
            nil
        case .item(let marker, let text):
            .item(marker: marker, "\(text) \(line)")
        case .paragraph(let text):
            .paragraph("\(text) \(line)")
        }
    }
}
