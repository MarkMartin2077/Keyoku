//
//  ImportDeckPresenter.swift
//  Keyoku
//

import SwiftUI

/// Makes a deck from a CSV, text or Anki file, after showing what's in it.
@Observable
@MainActor
class ImportDeckPresenter {

    static let previewCount = 5

    private let interactor: ImportDeckInteractor
    private let router: ImportDeckRouter

    private var imported: ImportedCards?
    private(set) var isReading: Bool = false
    private(set) var errorMessage: String?

    var deckName: String = ""
    var isSwapped: Bool = false

    init(interactor: ImportDeckInteractor, router: ImportDeckRouter) {
        self.interactor = interactor
        self.router = router
    }

    var hasCards: Bool {
        imported != nil
    }

    var cardCount: Int {
        imported?.cards.count ?? 0
    }

    var previewCards: [ImportedCard] {
        (imported?.cards.prefix(Self.previewCount) ?? []).map(oriented)
    }

    /// Says what won't be imported, and why.
    var notes: [String] {
        guard let imported else { return [] }
        var notes: [String] = []
        if imported.skippedCount > 0 {
            notes.append(String(localized: "Skipped because they had no question or no answer text: \(imported.skippedCount.formatted())"))
        }
        if imported.overLimitCount > 0 {
            notes.append(String(localized: "Left out because the deck would be too big: \(imported.overLimitCount.formatted()). Split the file to import the rest."))
        }
        return notes
    }

    var canImport: Bool {
        hasCards && !isReading && !trimmedName.isEmpty
    }

    private var trimmedName: String {
        deckName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func oriented(_ card: ImportedCard) -> ImportedCard {
        isSwapped ? ImportedCard(question: card.answer, answer: card.question) : card
    }

    // MARK: - Actions

    func onViewAppear(delegate: ImportDeckDelegate) {
        interactor.trackScreenEvent(event: Event.onAppear(delegate: delegate))
    }

    func onViewDisappear(delegate: ImportDeckDelegate) {
        interactor.trackEvent(event: Event.onDisappear(delegate: delegate))
    }

    func onFileSelected(result: Result<URL, Error>) {
        interactor.trackEvent(event: Event.onFileSelected)
        switch result {
        case .success(let url):
            Task { await readFile(at: url) }
        case .failure(let error):
            onReadFailed(error)
        }
    }

    func readFile(at url: URL) async {
        errorMessage = nil
        imported = nil
        isReading = true
        defer { isReading = false }
        do {
            let cards = try await interactor.readCards(from: url)
            imported = cards
            deckName = cards.suggestedName
            isSwapped = false
            interactor.trackEvent(event: Event.onReadSuccess(cardCount: cards.cards.count))
        } catch {
            onReadFailed(error)
        }
    }

    private func onReadFailed(_ error: Error) {
        interactor.trackEvent(event: Event.onReadFail(error: error))
        errorMessage = error.localizedDescription
    }

    func onImportPressed() {
        interactor.trackEvent(event: Event.onImportPressed(cardCount: cardCount, isSwapped: isSwapped))
        guard canImport, let imported else { return }

        do {
            try interactor.createDeck(
                name: trimmedName,
                color: .blue,
                imageUrl: nil,
                sourceText: "",
                flashcards: imported.cards.map(oriented).map { FlashcardModel(question: $0.question, answer: $0.answer) }
            )
            interactor.trackEvent(event: Event.onImportSuccess(cardCount: cardCount))
            interactor.playHaptic(option: .success)
            router.dismissScreen()
        } catch {
            interactor.trackEvent(event: Event.onImportFail(error: error))
            router.showSimpleAlert(
                title: String(localized: "Couldn't Import Deck"),
                subtitle: String(localized: "Please try again.")
            )
        }
    }

    func onCancelPressed() {
        interactor.trackEvent(event: Event.onCancelPressed)
        router.dismissScreen()
    }
}

extension ImportDeckPresenter {

    enum Event: LoggableEvent {
        case onAppear(delegate: ImportDeckDelegate)
        case onDisappear(delegate: ImportDeckDelegate)
        case onFileSelected
        case onReadSuccess(cardCount: Int)
        case onReadFail(error: Error)
        case onImportPressed(cardCount: Int, isSwapped: Bool)
        case onImportSuccess(cardCount: Int)
        case onImportFail(error: Error)
        case onCancelPressed

        var eventName: String {
            switch self {
            case .onAppear:         return "ImportDeckView_Appear"
            case .onDisappear:      return "ImportDeckView_Disappear"
            case .onFileSelected:   return "ImportDeckView_File_Selected"
            case .onReadSuccess:    return "ImportDeckView_Read_Success"
            case .onReadFail:       return "ImportDeckView_Read_Fail"
            case .onImportPressed:  return "ImportDeckView_Import_Pressed"
            case .onImportSuccess:  return "ImportDeckView_Import_Success"
            case .onImportFail:     return "ImportDeckView_Import_Fail"
            case .onCancelPressed:  return "ImportDeckView_Cancel_Pressed"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .onAppear(delegate: let delegate), .onDisappear(delegate: let delegate):
                return delegate.eventParameters
            case .onReadSuccess(cardCount: let count), .onImportSuccess(cardCount: let count):
                return ["card_count": count]
            case .onImportPressed(cardCount: let count, isSwapped: let isSwapped):
                return ["card_count": count, "is_swapped": isSwapped]
            case .onReadFail(error: let error), .onImportFail(error: let error):
                return error.eventParameters
            default:
                return nil
            }
        }

        var type: LogType {
            switch self {
            case .onReadFail:   return .warning
            case .onImportFail: return .severe
            default:            return .analytic
            }
        }
    }
}
