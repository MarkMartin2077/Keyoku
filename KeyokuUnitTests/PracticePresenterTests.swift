//
//  PracticePresenterTests.swift
//  KeyokuUnitTests
//

// Tests for the practice session: grading, undo, shuffle, completion and reminders.
// Uses in-memory mocks — no Firebase or simulator needed.

import Testing
@testable import Keyoku
import SwiftfulGamification
import Foundation

// MARK: - Mocks

@MainActor
private final class MockPracticeInteractor: PracticeInteractor {

    let mockLog = MockLogService()
    private(set) var decks: [String: DeckModel]
    private(set) var streakEventCount = 0
    private(set) var reminderRescheduleCount = 0
    private(set) var completedSessionCount = 0

    init(decks: [DeckModel]) {
        self.decks = Dictionary(uniqueKeysWithValues: decks.map { ($0.deckId, $0) })
    }

    func getDeck(id: String) -> DeckModel? { decks[id] }
    func updateDeck(_ deck: DeckModel) throws { decks[deck.deckId] = deck }
    func addStreakEvent(metadata: [String: GamificationDictionaryValue]) async throws -> StreakEvent {
        streakEventCount += 1
        return StreakEvent.mock(metadata: metadata)
    }
    func rescheduleStudyReminders() { reminderRescheduleCount += 1 }
    func incrementSessionCount() { completedSessionCount += 1 }

    let currentUser: UserModel? = nil
    let currentStreakData = CurrentStreakData(streakKey: "test", currentStreak: 0)
    let isPremium = true
    let isReminderEnabled = false
    let lastRatingPromptDate: Date? = nil
    let sessionsSinceLastRatingPrompt = 0
    let paywallLastShownDate: Date? = nil
    let sessionsSinceLastPaywall = 0
    let paywallNonContextualShowCount = 0
    func markFirstPracticeComplete() async throws { }
    func setPendingRatingPrompt() { }
    func incrementSessionsSinceLastRatingPrompt() { }
    func recordPaywallShown() { }
    func incrementSessionsSinceLastPaywall() { }

    // GlobalInteractor
    func trackEvent(eventName: String, parameters: [String: Any]?, type: LogType) {
        mockLog.trackEvent(event: AnyLoggableEvent(eventName: eventName, parameters: parameters, type: type))
    }
    func trackEvent(event: AnyLoggableEvent) { mockLog.trackEvent(event: event) }
    func trackEvent(event: LoggableEvent) { mockLog.trackEvent(event: event) }
    func trackScreenEvent(event: LoggableEvent) { mockLog.trackScreenView(event: event) }
    func playHaptic(option: HapticOption) { }
}

@MainActor
private final class MockPracticeRouter: PracticeRouter {
    var router: AnyRouter { fatalError("router not accessed in these tests") }
    func showPaywallView(delegate: PaywallDelegate) { }
    func showFirstDeckPremiumPromptModal(onSeeOfferPressed: @escaping () -> Void, onDismissPressed: @escaping () -> Void) { }
}

// MARK: - Helpers

private let deckId = "deck1"

private func makeCards(_ count: Int) -> [FlashcardModel] {
    (0..<count).map { index in
        FlashcardModel(
            flashcardId: "card\(index)",
            question: "Question \(index)",
            answer: "Answer \(index)",
            deckId: deckId,
            isLearned: true,
            repetitions: 3,
            interval: 15,
            easeFactor: 2.1,
            dueDate: Date(timeIntervalSince1970: 1_000_000 + Double(index)),
            stillLearningCount: 2
        )
    }
}

@MainActor
private func makePresenter(cardCount: Int) -> (PracticePresenter, MockPracticeInteractor) {
    let deck = DeckModel(deckId: deckId, name: "Test Deck", sourceText: "", flashcards: makeCards(cardCount))
    let interactor = MockPracticeInteractor(decks: [deck])
    return (PracticePresenter(interactor: interactor, router: MockPracticeRouter(), deck: deck), interactor)
}

@MainActor
private func waitUntil(_ condition: () -> Bool) async throws {
    for _ in 0..<200 where !condition() {
        try await Task.sleep(for: .milliseconds(5))
    }
}

// MARK: - Tests

@Suite("PracticePresenter — Session")
@MainActor
struct PracticePresenterTests {

    @Test("Opening a one-card deck does not count as a finished session")
    func openingOneCardDeckRecordsNothing() async throws {
        let (presenter, interactor) = makePresenter(cardCount: 1)

        presenter.onViewAppear(delegate: PracticeDelegate(deck: .mock))
        try await Task.sleep(for: .milliseconds(50))

        #expect(interactor.streakEventCount == 0)
        #expect(!interactor.mockLog.hasEvent(named: "PracticeView_Session_Complete"))
    }

    @Test("Grading the only card finishes the session once")
    func gradingOneCardDeckCompletes() async throws {
        let (presenter, interactor) = makePresenter(cardCount: 1)
        presenter.onViewAppear(delegate: PracticeDelegate(deck: .mock))

        presenter.onCardSwiped(isLearned: true)
        try await waitUntil { interactor.streakEventCount > 0 }

        #expect(presenter.isSessionComplete)
        #expect(interactor.completedSessionCount == 1)
        #expect(interactor.streakEventCount == 1)
    }

    @Test("Finishing a session reschedules reminders from the saved cards")
    func completionReschedulesReminders() async throws {
        let (presenter, interactor) = makePresenter(cardCount: 1)

        presenter.onCardSwiped(isLearned: true)
        try await waitUntil { interactor.reminderRescheduleCount > 0 }

        #expect(interactor.reminderRescheduleCount == 1)
    }

    @Test("Undo restores the card's whole review schedule", arguments: [true, false])
    func undoRestoresSchedule(isLearned: Bool) throws {
        let (presenter, interactor) = makePresenter(cardCount: 2)

        presenter.onCardSwiped(isLearned: isLearned)
        let graded = try #require(interactor.decks[deckId]?.flashcards.first)
        #expect(graded.dueDate != Date(timeIntervalSince1970: 1_000_000))

        presenter.onUndoPressed()

        let restored = try #require(interactor.decks[deckId]?.flashcards.first)
        #expect(restored.isLearned)
        #expect(restored.repetitions == 3)
        #expect(restored.interval == 15)
        #expect(restored.easeFactor == 2.1)
        #expect(restored.dueDate == Date(timeIntervalSince1970: 1_000_000))
        #expect(restored.stillLearningCount == 2)
        #expect(presenter.selectedIndex == 0)
        #expect(!presenter.canUndo)
    }

    @Test("Shuffling keeps progress and never brings back graded cards")
    func shuffleKeepsProgress() {
        let (presenter, _) = makePresenter(cardCount: 10)
        presenter.onCardSwiped(isLearned: true)
        presenter.onCardSwiped(isLearned: false)

        presenter.onShufflePressed()

        #expect(presenter.selectedIndex == 2)
        #expect(presenter.learnedCount == 1)
        #expect(presenter.stillLearningCount == 1)
        #expect(presenter.flashcards.prefix(2).map(\.flashcardId) == ["card0", "card1"])
        #expect(Set(presenter.flashcards.map(\.flashcardId)).count == 10)
    }

    @Test("Shuffling a finished session does not restart it")
    func shuffleAfterCompletionDoesNothing() {
        let (presenter, _) = makePresenter(cardCount: 2)
        presenter.onCardSwiped(isLearned: true)
        presenter.onCardSwiped(isLearned: true)

        presenter.onShufflePressed()

        #expect(presenter.isSessionComplete)
    }

    @Test("Practice Again starts over with nothing to undo")
    func practiceAgainClearsUndo() {
        let (presenter, _) = makePresenter(cardCount: 2)
        presenter.onCardSwiped(isLearned: true)
        presenter.onCardSwiped(isLearned: true)

        presenter.onPracticeAgainPressed()

        #expect(presenter.selectedIndex == 0)
        #expect(!presenter.canUndo)
    }
}

// MARK: - Sessions Across Decks

@Suite("PracticePresenter — Sessions across decks")
@MainActor
struct PracticeSessionTests {

    @Test("Study Now offers to keep going while cards are left, then stops offering")
    func keepStudying() {
        let deck = DeckModel(deckId: deckId, name: "Test Deck", sourceText: "", flashcards: makeCards(StudyQueue.sessionSize + 1))
        let interactor = MockPracticeInteractor(decks: [deck])
        let presenter = PracticePresenter(interactor: interactor, router: MockPracticeRouter(), session: .studyNow, decks: [deck])

        #expect(presenter.flashcards.count == StudyQueue.sessionSize)
        for _ in 0..<StudyQueue.sessionSize { presenter.onCardSwiped(isLearned: true) }
        #expect(presenter.practiceAgainTitle == "Keep Studying")

        presenter.onPracticeAgainPressed()
        #expect(presenter.flashcards.count == 1)
        presenter.onCardSwiped(isLearned: true)
        #expect(presenter.practiceAgainTitle == nil)
    }
}
