//
//  DeckDetailPresenter+ManageDeck.swift
//  Keyoku
//

import SwiftUI

struct ExportedFile: Identifiable {
    let url: URL

    var id: URL { url }
}

// Exporting, resetting and deleting the whole deck. The last two ask first, because neither can be undone.
extension DeckDetailPresenter {

    var canExport: Bool {
        deck?.flashcards.isEmpty == false
    }

    func onExportPressed(format: CardExportFormat) {
        interactor.trackEvent(event: Event.onExportPressed(format: format))
        guard let deck else { return }
        do {
            exportedFile = ExportedFile(url: try interactor.exportFile(for: deck, format: format))
        } catch {
            interactor.trackEvent(event: Event.onExportFail(error: error))
            router.showAlert(error: error)
        }
    }

    var canResetProgress: Bool {
        learnedCount > 0 || hasSRSData
    }

    func onResetLearnedStatus() {
        interactor.trackEvent(event: Event.onResetLearnedStatus)
        router.showResetProgressAlert { [weak self] in
            self?.resetProgress()
        }
    }

    func onDeleteDeckPressed() {
        interactor.trackEvent(event: Event.onDeleteDeckPressed)
        router.showDeleteDeckAlert(deckName: deckName) { [weak self] in
            self?.deleteDeck()
        }
    }

    private func resetProgress() {
        guard let currentDeck = deck else { return }

        let resetFlashcards = currentDeck.flashcards.map { card in
            FlashcardModel(flashcardId: card.flashcardId, question: card.question, answer: card.answer, deckId: card.deckId)
        }

        let updatedDeck = DeckModel(
            deckId: currentDeck.deckId,
            name: currentDeck.name,
            color: currentDeck.color,
            imageUrl: currentDeck.imageUrl,
            sourceText: currentDeck.sourceText,
            createdAt: currentDeck.createdAt,
            flashcards: resetFlashcards,
            clickCount: currentDeck.clickCount,
            lastStudiedAt: currentDeck.lastStudiedAt
        )

        do {
            try interactor.updateDeck(updatedDeck)
            interactor.trackEvent(event: Event.onResetLearnedStatusSuccess(cardCount: resetFlashcards.count))
            interactor.playHaptic(option: .medium)
        } catch {
            interactor.trackEvent(event: Event.onResetLearnedStatusFail(error: error))
            router.showAlert(error: error)
        }
    }

    private func deleteDeck() {
        do {
            try interactor.deleteDeck(id: deckId)
            interactor.trackEvent(event: Event.onDeleteDeckSuccess(deckId: deckId))
            router.dismissScreen()
        } catch {
            interactor.trackEvent(event: Event.onDeleteDeckFail(error: error))
            router.showAlert(error: error)
        }
    }
}
