import Foundation
import SwiftData
import Testing
@testable import StreamHub

struct DisplayCopyTests {
    @Test func replacesSpacedAndUnspacedEmDashes() {
        #expect("Title\u{2014}Subtitle".uiDisplay == "Title - Subtitle")
        #expect("Title \u{2014} Subtitle".uiDisplay == "Title - Subtitle")
        #expect("A\t\u{2014}\tB".uiDisplay == "A - B")
        #expect("A\u{2014}B\u{2014}C".uiDisplay == "A - B - C")
        #expect(!"\u{2014}".uiDisplay.contains("\u{2014}"))
    }

    @Test func leavesOtherCharactersUnchanged() {
        let text = "Spider-Man: Part II · 2024"
        #expect(text.uiDisplay == text)
        #expect("".uiDisplay == "")
    }

    @MainActor @Test func originalTitleAndBackupRemainIntact() throws {
        let container = try LibraryPersistence.makeContainer(inMemory: true)
        let original = "Film\u{2014}Title"
        let item = try LibraryRepository.add(title: original, kind: .movie, link: nil, in: container.mainContext)
        #expect(item.title == original)
        #expect(item.title.uiDisplay == "Film - Title")
        let backup = try LibraryRepository.export(in: container.mainContext)
        let decoded = try JSONDecoder().decode(LibraryBackup.self, from: Data(backup.utf8))
        #expect(decoded.items.first?.title == original)
    }
}
