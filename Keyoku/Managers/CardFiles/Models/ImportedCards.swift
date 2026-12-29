//
//  ImportedCards.swift
//  Keyoku
//

import Foundation

struct ImportedCard: Equatable, Sendable {
    let question: String
    let answer: String
}

/// The cards read from a file, before they become a deck.
struct ImportedCards: Equatable, Sendable {

    /// A deck is stored as one Firestore document, which can't be over 1 MB.
    static let maximumDeckBytes = 900_000
    /// Roughly what a card's ids, schedule and field names take up beside its text.
    static let bytesPerCardOverhead = 350

    let suggestedName: String
    let cards: [ImportedCard]
    /// Rows or notes without both a question and an answer, such as image-only Anki notes.
    let skippedCount: Int
    /// Usable cards left out because the deck would be too big to store.
    let overLimitCount: Int

    /// `nil` stands for a row or note that couldn't be turned into a card.
    init(suggestedName: String, candidates: [ImportedCard?]) {
        let usable = candidates.compactMap { $0 }
        var bytes = 0
        let fitting = usable.prefix { card in
            bytes += card.question.utf8.count + card.answer.utf8.count + Self.bytesPerCardOverhead
            return bytes <= Self.maximumDeckBytes
        }
        self.suggestedName = suggestedName
        self.cards = Array(fitting)
        self.skippedCount = candidates.count - usable.count
        self.overLimitCount = usable.count - fitting.count
    }
}

enum CardFileError: LocalizedError, Equatable {
    case unreadable
    case noCards
    case tooLarge
    case newerAnkiFormat

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return String(localized: "This file couldn't be read. Choose a CSV, text or Anki .apkg file.")
        case .noCards:
            return String(localized: "No cards were found. Each row needs a question and an answer in separate columns.")
        case .tooLarge:
            return String(localized: "This file is too large to import.")
        case .newerAnkiFormat:
            return String(localized: "This Anki file uses a newer format. In Anki, export it again with \"Support older Anki versions\" turned on.")
        }
    }
}
