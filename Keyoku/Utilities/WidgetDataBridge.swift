//
//  WidgetDataBridge.swift
//  Keyoku
//
//  Created by Mark Martin on 2/12/26.
//

import WidgetKit

enum WidgetDataBridge {

    /// Hands the widget what it needs from the decks. An empty array clears it, as when signing out.
    static func update(decks: [DeckModel]) {
        guard WidgetDataStore.save(widgetData(for: decks)) else { return }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func widgetData(for decks: [DeckModel]) -> WidgetData {
        let cards = decks.flatMap(\.flashcards)
        let recentDecks = decks
            .sorted { ($0.lastStudiedAt ?? $0.createdAt) > ($1.lastStudiedAt ?? $1.createdAt) }
            .prefix(3)
            .map { WidgetDeckItem(id: $0.deckId, name: $0.name, color: $0.color, cardCount: $0.flashcards.count) }

        return WidgetData(
            deckCount: decks.count,
            newCardCount: cards.filter(\.isNew).count,
            // Cards learned before review dates existed are due straight away.
            dueDates: cards.filter { !$0.isNew }.map { $0.dueDate ?? .distantPast }.sorted(),
            recentDecks: Array(recentDecks)
        )
    }
}
