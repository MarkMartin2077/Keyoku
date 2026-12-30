//
//  StudyQueue.swift
//  Keyoku
//

import Foundation

/// The cards a "Study Now" session covers: due reviews first (most overdue leading),
/// then new cards, kept to a size someone can finish in one sitting.
struct StudyQueue {

    static let sessionSize = 20

    /// This session's cards, in study order.
    let cards: [FlashcardModel]
    /// Every due card, including any that don't fit in this session.
    let dueCount: Int
    /// Every new card, including any that don't fit in this session.
    let newCount: Int
    /// When the next card becomes due. `nil` when no card is scheduled for later.
    let nextReviewDate: Date?

    var isEmpty: Bool {
        cards.isEmpty
    }

    init(decks: [DeckModel], now: Date = .now) {
        let allCards = decks.flatMap(\.flashcards)
        let due = allCards
            .filter { $0.isDue(at: now) }
            .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        let new = allCards.filter(\.isNew)

        self.cards = Array((due + new).prefix(Self.sessionSize))
        self.dueCount = due.count
        self.newCount = new.count
        self.nextReviewDate = allCards.compactMap(\.dueDate).filter { $0 > now }.min()
    }
}

/// A practice session that draws cards from every deck.
enum StudySession: String {
    case studyNow = "study_now"
    case reviewDue = "review_due"
    case stillLearning = "still_learning"

    var title: String {
        switch self {
        case .studyNow:         return String(localized: "Study Now")
        case .reviewDue:        return String(localized: "Review Due")
        case .stillLearning:    return String(localized: "Still Learning")
        }
    }

    func cards(in decks: [DeckModel]) -> [FlashcardModel] {
        let allCards = decks.flatMap(\.flashcards)
        switch self {
        case .studyNow:
            return StudyQueue(decks: decks).cards
        case .reviewDue:
            return allCards
                .filter(\.isDue)
                .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        case .stillLearning:
            return allCards
                .filter { !$0.isLearned }
                .sorted { $0.stillLearningCount > $1.stillLearningCount }
        }
    }
}
