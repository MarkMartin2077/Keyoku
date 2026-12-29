//
//  ImportDeckInteractor.swift
//  Keyoku
//

import SwiftUI

@MainActor
protocol ImportDeckInteractor: GlobalInteractor {
    func readCards(from url: URL) async throws -> ImportedCards
    func createDeck(name: String, color: DeckColor, imageUrl: String?, sourceText: String, flashcards: [FlashcardModel]) throws
}

extension CoreInteractor: ImportDeckInteractor { }
