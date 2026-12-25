import Testing
@testable import Yap


struct MarkdownTests {
    @Test func markdownIsReadIntoBlocks() {
        let markdown = """
            # How to write

            - Remove filler words. When the speaker
              corrects themselves, keep the correction.
            2. Add **punctuation**.

            Keep the tone
            of the speaker.
            """
        #expect(MarkdownBlock.read(markdown) == [
            .heading("How to write"),
            .item(marker: "•", "Remove filler words. When the speaker corrects themselves, keep the correction."),
            .item(marker: "2.", "Add **punctuation**."),
            .paragraph("Keep the tone of the speaker."),
        ])
    }
}
