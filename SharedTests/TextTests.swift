import Foundation
import Testing
@testable import Yap


struct TextTests {
    @Test(arguments: [
        ("Hello", "", "", "Hello"),
        ("world", "Hello", "", " world"),
        ("world", "Hello ", "", "world"),
        ("Next one.", "Done.", "", " Next one."),
        ("quoted", "(", ")", "quoted"),
        ("big", "a ", "dog", "big "),
        ("line", "first\n", "", "line"),
        (", and more", "One", "", ", and more"),
        ("世界", "你好", "", "世界"),
    ])
    func spacesSeparateWords(text: String, before: String, after: String, expected: String) {
        #expect(TextSpacing.addSpaces(to: text, before: before, after: after) == expected)
    }

    @Test func vocabularyKeepsOnlyTermsTheServiceAccepts() {
        let longTerm = String(repeating: "a", count: 101)
        #expect(Preferences.readTerms(" Nguyen \n\n\(longTerm)\nKubernetes") == ["Nguyen", "Kubernetes"])

        let manyTerms = (0..<600).map(String.init).joined(separator: "\n")
        #expect(Preferences.readTerms(manyTerms).count == 500)
    }

    @Test func serversNeedHTTPSUnlessTheyAreLocal() {
        #expect(Preferences.readServer("example.com/")?.absoluteString == "https://example.com")
        #expect(Preferences.readServer("http://localhost:8000")?.absoluteString == "http://localhost:8000")
        #expect(Preferences.readServer("http://example.com") == nil)
        #expect(Preferences.readServer("") == nil)
    }

    @Test func usageResetsAtMidnightUTC() throws {
        let evening = try Date("2026-12-24T23:30:00Z", strategy: .iso8601)
        let midnight = try Date("2026-12-25T00:00:00Z", strategy: .iso8601)
        #expect(Usage.nextReset(after: evening) == midnight)
    }

    @Test func recentTextsAreSavedInTheirFile() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let recentTexts = RecentTexts(maximumCount: 2, file: file)

        for text in ["One.", "Two.", "Three."] {
            recentTexts.add(Dictation.Result(text: text, isCorrected: true))
        }

        #expect(RecentTexts(file: file).texts.map(\.text) == ["Three.", "Two."])
        recentTexts.delete(try #require(recentTexts.texts.first))
        #expect(RecentTexts(file: file).texts.map(\.text) == ["Two."])
        recentTexts.deleteAll()
        #expect(RecentTexts(file: file).texts.isEmpty)
    }
}
