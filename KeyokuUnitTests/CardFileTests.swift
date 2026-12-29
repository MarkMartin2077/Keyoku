//
//  CardFileTests.swift
//  KeyokuUnitTests
//

// Tests for importing cards from CSV, text and Anki files, and exporting them.

import Testing
@testable import Keyoku
import Foundation

private func cards(in text: String) throws -> [ImportedCard?] {
    try CardTextFile.candidates(in: Data(text.utf8))
}

@Suite("Card files — CSV and text")
struct CardTextFileTests {

    @Test("Reads quoted fields with commas, quotes and line breaks")
    func quotedFields() throws {
        let result = try cards(in: "question,answer\r\n\"Red, green?\",\"He said \"\"yes\"\"\nthen left\"\r\nQ2,A2\r\n")
        #expect(result == [
            ImportedCard(question: "Red, green?", answer: "He said \"yes\"\nthen left"),
            ImportedCard(question: "Q2", answer: "A2")
        ])
    }

    @Test("Detects the delimiter", arguments: ["\t", ";", ","])
    func delimiter(_ delimiter: String) throws {
        let result = try cards(in: "Hola\(delimiter)Hello\nAdiós\(delimiter)Goodbye")
        #expect(result == [ImportedCard(question: "Hola", answer: "Hello"), ImportedCard(question: "Adiós", answer: "Goodbye")])
    }

    @Test("Commas in tab-separated text stay in the card")
    func commasInTabs() throws {
        #expect(try cards(in: "One, two\tA, b\nThree\tC") == [
            ImportedCard(question: "One, two", answer: "A, b"), ImportedCard(question: "Three", answer: "C")
        ])
    }

    @Test("Named columns are found in any order")
    func namedColumns() throws {
        #expect(try cards(in: "id,Back,Front\n7,Paris,Capital of France?") == [ImportedCard(question: "Capital of France?", answer: "Paris")])
    }

    @Test("A row without an answer isn't a card")
    func missingAnswer() throws {
        #expect(try cards(in: "Q1,A1\nQ2,\nQ3") == [ImportedCard(question: "Q1", answer: "A1"), nil, nil])
    }

    @Test("Reads Anki's text export and ignores its deck and tag columns")
    func ankiText() throws {
        let text = "#separator:tab\n#html:true\n#deck column:1\n#tags column:4\nBio\tWhat is <b>ATP</b>?\tEnergy&nbsp;carrier\tcells"
        #expect(try cards(in: text) == [ImportedCard(question: "What is ATP?", answer: "Energy carrier")])
    }

    @Test("Markup in a plain CSV is kept as text")
    func plainMarkup() throws {
        #expect(try cards(in: "What does <b> do?,Makes text bold") == [ImportedCard(question: "What does <b> do?", answer: "Makes text bold")])
    }

    @Test("Reads UTF-16 and Windows text")
    func encodings() throws {
        let expected: [ImportedCard?] = [ImportedCard(question: "café", answer: "coffee")]
        #expect(try CardTextFile.candidates(in: #require("café,coffee".data(using: .utf16))) == expected)
        #expect(try CardTextFile.candidates(in: #require("café,coffee".data(using: .windowsCP1252))) == expected)
    }

    @Test("A binary file is rejected")
    func binary() {
        #expect(throws: CardFileError.unreadable) { try CardTextFile.candidates(in: Data([0x50, 0x4B, 0, 0, 1])) }
    }

    @Test("Exported cards import back unchanged", arguments: CardExportFormat.allCases)
    func roundTrip(_ format: CardExportFormat) throws {
        let originals = [("A, \"b\"; c\td", "line 1\nline 2"), ("#hash", "日本語 é"), ("x < y & z", "<b>")]
        let data = CardTextFile.data(for: originals.map { FlashcardModel(question: $0.0, answer: $0.1) }, format: format)
        #expect(try CardTextFile.candidates(in: data) == originals.map { ImportedCard(question: $0.0, answer: $0.1) })
    }
}

@Suite("Card files — Anki packages")
struct AnkiPackageTests {

    /// Four notes: basic, two-blank cloze, image-only question, and an empty second field.
    private static let package = """
        UEsDBBQAAAAIAG4GnV2/BhYiLAEAAAAEAAARAAAAY29sbGVjdGlvbi5hbmtpMjHtkbFOwzAQhu2kYmPumKMDAgkF0UoMJqRAFSREh0K7IMTgJE\
        5r1bGN7QiqKm/Bwlsg8Ro8FGkRCwtD1366//Tf6XTLP74bcsegUKakDnrIQxijCwCEGvujX3Cj1p/5PzwUvn/sro7xJ2pqy+bc4p12u41fHE0F\
        k8oxu27e4D65nCQwubwaJrBeHfAcuHRsygxow0tqFjBniyMoRG7BsVd3uMqmhUcIf+E3/NyYLRsRtHyUdGFfuDPo9YPggVl4tKqSOaFhqXtPe7\
        6PbiJeTsGa7LxDQy2nnTjQPHOVYaCkWJx6PrKTGYPlMjshZMaocXUNuiq1Xe26hKRCqZyQQlQ8r+swaKI0tIt9NI/SeEA1d1REx2kMqoBrQ2XG\
        +sGIGm6j1MRKgmu+jxmX7BtQSwMEFAAAAAgAbgadXYMW3IwDAAAAAQAAAAEAAAB4qwAAUEsBAhQDFAAAAAgAbgadXb8GFiIsAQAAAAQAABEAAA\
        AAAAAAAAAAAKSBAAAAAGNvbGxlY3Rpb24uYW5raTIxUEsBAhQDFAAAAAgAbgadXYMW3IwDAAAAAQAAAAEAAAAAAAAAAAAAAIABWwEAAHhQSwUG\
        AAAAAAIAAgBuAAAAfQEAAAAA
        """

    /// Only has the compressed database that newer Anki versions write.
    private static let newerPackage = """
        UEsDBBQAAAAAAG4GnV2vd9JiAQAAAAEAAAASAAAAY29sbGVjdGlvbi5hbmtpMjFielBLAwQUAAAAAABuBp1dr3fSYgEAAAABAAAAEAAAAGNvbG\
        xlY3Rpb24uYW5raTJ6UEsBAhQDFAAAAAAAbgadXa930mIBAAAAAQAAABIAAAAAAAAAAAAAAIABAAAAAGNvbGxlY3Rpb24uYW5raTIxYlBLAQIU\
        AxQAAAAAAG4GnV2vd9JiAQAAAAEAAAAQAAAAAAAAAAAAAACAATEAAABjb2xsZWN0aW9uLmFua2kyUEsFBgAAAAACAAIAfgAAAGAAAAAAAA==
        """

    @Test("Reads basic and cloze notes and strips markup")
    func reads() throws {
        let data = try #require(Data(base64Encoded: Self.package))
        #expect(try AnkiPackage.candidates(in: data) == [
            ImportedCard(question: "Capital of France?", answer: "Paris\non the Seine"),
            ImportedCard(question: "The […] pumps blood.", answer: "heart"),
            ImportedCard(question: "The heart pumps [fluid].", answer: "blood"),
            nil,
            ImportedCard(question: "2 < 3?", answer: "Yes")
        ])
    }

    @Test("Explains how to re-export a newer package")
    func newerFormat() throws {
        let data = try #require(Data(base64Encoded: Self.newerPackage))
        #expect(throws: CardFileError.newerAnkiFormat) { try AnkiPackage.candidates(in: data) }
    }

    @Test("A cut-off or corrupted package fails without crashing")
    func damaged() throws {
        let data = try #require(Data(base64Encoded: Self.package))
        for length in stride(from: 0, to: data.count, by: 7) {
            #expect(throws: CardFileError.self) { try AnkiPackage.candidates(in: data.prefix(length)) }
        }
        for offset in data.indices {
            var damaged = data
            damaged[offset] ^= 0xFF
            _ = try? AnkiPackage.candidates(in: damaged)
        }
    }
}

@Suite("Card files — Manager")
@MainActor
struct CardFileManagerTests {

    private func makeManager() -> (CardFileManager, MockLogService) {
        let mockLog = MockLogService()
        return (CardFileManager(logManager: LogManager(services: [mockLog])), mockLog)
    }

    @Test("Exports a deck to a file and reads it back")
    func exportAndRead() async throws {
        let (manager, mockLog) = makeManager()
        let deck = DeckModel(name: "Bio/Chem: 1", sourceText: "", flashcards: [FlashcardModel(question: "Q", answer: "A")])

        let url = try manager.exportFile(for: deck, format: .csv)
        let imported = try await manager.readCards(from: url)

        #expect(url.lastPathComponent == "Bio-Chem- 1.csv")
        #expect(imported == ImportedCards(suggestedName: "Bio-Chem- 1", candidates: [ImportedCard(question: "Q", answer: "A")]))
        for event in ["Export_Start", "Export_Success", "Read_Start", "Read_Success"] {
            #expect(mockLog.hasEvent(named: "CardFileMan_\(event)"))
        }
    }

    @Test("A file with no usable cards throws and is tracked")
    func noCards() async throws {
        let (manager, mockLog) = makeManager()
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).csv")
        try Data("just one column\nanother".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        await #expect(throws: CardFileError.noCards) { try await manager.readCards(from: url) }
        #expect(mockLog.hasEvent(named: "CardFileMan_Read_Fail"))
    }

    @Test("Cards past the storage limit are left out and counted")
    func overLimit() {
        let big = ImportedCard(question: String(repeating: "q", count: 400_000), answer: "a")
        let imported = ImportedCards(suggestedName: "Big", candidates: [big, nil, big, big])
        #expect(imported.cards.count == 2)
        #expect(imported.skippedCount == 1)
        #expect(imported.overLimitCount == 1)
    }
}
