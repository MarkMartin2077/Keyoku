//
//  DecksPresenter.swift
//  Keyoku
//
//  Created by Mark Martin on 2/9/26.
//

import SwiftUI

/// Deck list presenter that provides searchable, full-list access to all user decks.
///
/// Supports text-based filtering, deck sorting with persistence, deck creation with
/// free-tier limit enforcement, swipe-to-delete, and a first-deck premium prompt
/// after initial deck creation.
@Observable
@MainActor
class DecksPresenter {

    private let interactor: DecksInteractor
    private let router: DecksRouter

    var searchText = ""
    var sortOption: DeckSortOption

    var decks: [DeckModel] {
        interactor.decks
    }

    var filteredDecks: [DeckModel] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        let filtered = query.isEmpty ? decks : decks.filter { $0.name.lowercased().localizedStandardContains(query) }
        return filtered.sorted(by: sortOption)
    }

    var canCreateDeck: Bool {
        interactor.isPremium || decks.count < interactor.freeTierDeckLimit
    }

    init(interactor: DecksInteractor, router: DecksRouter) {
        self.interactor = interactor
        self.router = router
        self.sortOption = interactor.deckSortOption
    }

    func onFirstAppear(delegate: DecksDelegate) {
        interactor.loadDecks()
        interactor.trackEvent(event: Event.onFirstAppear(delegate: delegate))
    }

    func onViewAppear(delegate: DecksDelegate) {
        interactor.trackScreenEvent(event: Event.onAppear(delegate: delegate))
    }

    func onViewDisappear(delegate: DecksDelegate) {
        interactor.trackEvent(event: Event.onDisappear(delegate: delegate))
    }

    func onSortOptionSelected(_ option: DeckSortOption) {
        sortOption = option
        interactor.saveDeckSortOption(option)
        interactor.trackEvent(event: Event.sortOptionSelected(option: option))
    }

    func onImportPressed() {
        interactor.trackEvent(event: Event.onImportPressed)

        guard canCreateDeck else {
            interactor.trackEvent(event: Event.onAddDeckLimitHit)
            router.showPaywallView(delegate: PaywallDelegate(source: "decks_import_deck_limit"))
            return
        }
        router.showImportDeckView()
    }

    func onAddDeckPressed() {
        interactor.trackEvent(event: Event.onAddDeckPressed)

        guard canCreateDeck else {
            interactor.trackEvent(event: Event.onAddDeckLimitHit)
            router.showPaywallView(delegate: PaywallDelegate(source: "decks_deck_limit"))
            return
        }

        let hadCreatedFirstDeck = interactor.currentUser?.didCreateFirstDeck == true
        let wasPremium = interactor.isPremium
        let deckCountBefore = interactor.decks.count

        router.showCreateContentView(onDismiss: { [weak self] in
            guard let self else { return }
            guard !hadCreatedFirstDeck,
                  !wasPremium,
                  interactor.decks.count > deckCountBefore else { return }

            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(0.6))
                self?.showFirstDeckPremiumPrompt()
            }
        })
    }

    private func showFirstDeckPremiumPrompt() {
        interactor.trackEvent(event: Event.firstDeckPaywallShown)
        interactor.recordPaywallShown()
        router.showFirstDeckPremiumPromptModal(
            onSeeOfferPressed: { [weak self] in
                self?.router.dismissModal()
                self?.interactor.trackEvent(event: Event.firstDeckPaywallAccepted)
                self?.router.showPaywallView(delegate: PaywallDelegate(source: "first_deck_created"))
            },
            onDismissPressed: { [weak self] in
                self?.router.dismissModal()
                self?.interactor.trackEvent(event: Event.firstDeckPaywallDismissed)
            }
        )
    }

    func onDeckPressed(deck: DeckModel) {
        interactor.trackEvent(event: Event.onDeckPressed(deck: deck))
        router.showDeckDetailView(deck: deck)
    }

    func onDeleteDecks(at indexSet: IndexSet) {
        guard let index = indexSet.first, filteredDecks.indices.contains(index) else { return }
        let deck = filteredDecks[index]
        interactor.trackEvent(event: Event.onDeleteDeckPressed(deck: deck))

        router.showDeleteDeckAlert(deckName: deck.name) { [weak self] in
            guard let self else { return }
            do {
                try interactor.deleteDeck(id: deck.deckId)
                interactor.trackEvent(event: Event.onDeleteDeckSuccess(deckId: deck.deckId))
            } catch {
                interactor.trackEvent(event: Event.onDeleteDeckFail(error: error))
                router.showAlert(error: error)
            }
        }
    }
}

extension DecksPresenter {

    enum Event: LoggableEvent {
        case onFirstAppear(delegate: DecksDelegate)
        case onAppear(delegate: DecksDelegate)
        case onDisappear(delegate: DecksDelegate)
        case onAddDeckPressed
        case onImportPressed
        case onDeckPressed(deck: DeckModel)
        case onDeleteDeckPressed(deck: DeckModel)
        case onDeleteDeckSuccess(deckId: String)
        case onDeleteDeckFail(error: Error)
        case onAddDeckLimitHit
        case firstDeckPaywallShown
        case firstDeckPaywallAccepted
        case firstDeckPaywallDismissed
        case sortOptionSelected(option: DeckSortOption)

        var eventName: String {
            switch self {
            case .onFirstAppear:            return "DecksView_FirstAppear"
            case .onAppear:                 return "DecksView_Appear"
            case .onDisappear:              return "DecksView_Disappear"
            case .onImportPressed:          return "DecksView_Import_Pressed"
            case .onAddDeckPressed:         return "DecksView_AddDeck_Pressed"
            case .onDeckPressed:            return "DecksView_Deck_Pressed"
            case .onDeleteDeckPressed:      return "DecksView_DeleteDeck_Pressed"
            case .onDeleteDeckSuccess:      return "DecksView_DeleteDeck_Success"
            case .onDeleteDeckFail:         return "DecksView_DeleteDeck_Fail"
            case .onAddDeckLimitHit:        return "DecksView_DeckLimit_Hit"
            case .firstDeckPaywallShown:     return "DecksView_FirstDeck_Paywall_Shown"
            case .firstDeckPaywallAccepted:  return "DecksView_FirstDeck_Paywall_Accepted"
            case .firstDeckPaywallDismissed: return "DecksView_FirstDeck_Paywall_Dismissed"
            case .sortOptionSelected:       return "DecksView_SortOption_Selected"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .onFirstAppear(delegate: let delegate), .onAppear(delegate: let delegate), .onDisappear(delegate: let delegate):
                return delegate.eventParameters
            case .onDeckPressed(deck: let deck), .onDeleteDeckPressed(deck: let deck):
                return deck.eventParameters
            case .onDeleteDeckSuccess(deckId: let deckId):
                return ["deck_id": deckId]
            case .onDeleteDeckFail(error: let error):
                return error.eventParameters
            case .sortOptionSelected(option: let option):
                return ["sort_option": option.rawValue]
            default:
                return nil
            }
        }

        var type: LogType {
            switch self {
            case .onDeleteDeckFail:
                return .severe
            default:
                return .analytic
            }
        }
    }

}

private extension Array where Element == DeckModel {
    func sorted(by option: DeckSortOption) -> [DeckModel] {
        switch option {
        case .recentlyStudied:
            return sorted { lhs, rhs in
                switch (lhs.lastStudiedAt, rhs.lastStudiedAt) {
                case (nil, nil):       return lhs.createdAt > rhs.createdAt
                case (nil, _):         return false
                case (_, nil):         return true
                case (let lhsDate?, let rhsDate?): return lhsDate > rhsDate
                }
            }
        case .alphabetical:
            return sorted { $0.name.lowercased() < $1.name.lowercased() }
        case .mostDue:
            return sorted { lhs, rhs in
                let lhsDue = lhs.dueCount
                let rhsDue = rhs.dueCount
                if lhsDue != rhsDue { return lhsDue > rhsDue }
                return lhs.name.lowercased() < rhs.name.lowercased()
            }
        case .mostCards:
            return sorted { lhs, rhs in
                if lhs.flashcards.count != rhs.flashcards.count {
                    return lhs.flashcards.count > rhs.flashcards.count
                }
                return lhs.name.lowercased() < rhs.name.lowercased()
            }
        }
    }
}
