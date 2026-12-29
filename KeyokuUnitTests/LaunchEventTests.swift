//
//  LaunchEventTests.swift
//  KeyokuUnitTests
//

// Tests for widget taps, links, notifications and quick actions that open the app at a certain screen.

import Testing
@testable import Keyoku
import Foundation

@MainActor
private final class MockHomeInteractor: HomeInteractor {
    var decks: [DeckModel] = []
    let currentUser: UserModel? = nil
    let isPremium = false
    let freeTierDeckLimit = 5
    let currentStreakData = CurrentStreakData.blank(streakKey: "test")
    let homePracticeLayout = HomePracticeLayoutOption.expanded
    let pendingRatingPrompt = false

    func loadDecks() { }
    func getDeck(id: String) -> DeckModel? { decks.first { $0.deckId == id } }
    func updateDeck(_ deck: DeckModel) throws { }
    func schedulePushNotificationsForTheNextWeek(dueCount: Int, stillLearningCount: Int) { }
    func parseSpotlightIdentifier(_ identifier: String) -> (type: String, id: String)? { nil }
    func clearPendingRatingPrompt() { }
    func recordRatingPromptShown() { }
    func trackEvent(eventName: String, parameters: [String: Any]?, type: LogType) { }
    func trackEvent(event: AnyLoggableEvent) { }
    func trackEvent(event: LoggableEvent) { }
    func trackScreenEvent(event: LoggableEvent) { }
    func playHaptic(option: HapticOption) { }
}

@MainActor
private final class MockHomeRouter: HomeRouter {
    var router: AnyRouter { fatalError("Not used in these tests") }
    private(set) var shown: [String] = []

    func showDevSettingsView() { }
    func showDeckDetailView(deck: DeckModel) { shown.append("deck \(deck.deckId)") }
    func showCreateContentView(onDismiss: (() -> Void)?) { shown.append("create") }
    func showDecksView(delegate: DecksDelegate) { }
    func showPaywallView(delegate: PaywallDelegate) { }
    func showCrossDeckPracticeView(session: StudySession, decks: [DeckModel]) { shown.append("practice") }
}

@Suite("Opening the app from a widget, link or quick action")
@MainActor
struct LaunchEventTests {

    private let interactor = MockHomeInteractor()
    private let router = MockHomeRouter()
    private let presenter: HomePresenter

    init() {
        presenter = HomePresenter(interactor: interactor, router: router)
    }

    private func link(_ string: String) throws -> LaunchEvent {
        LaunchEvent(source: .url(try #require(URL(string: string))))
    }

    @Test("A widget tap opens the session or deck when decks are loaded")
    func decksLoaded() throws {
        interactor.decks = [DeckModel.mocks[0]]
        presenter.onLaunchEvent(try link("keyoku://study"))
        presenter.onLaunchEvent(try link("keyoku://deck?id=\(DeckModel.mocks[0].deckId)"))
        #expect(router.shown == ["practice", "deck \(DeckModel.mocks[0].deckId)"])
    }

    @Test("A widget tap that launches the app waits for decks, then opens once")
    func waitsForDecks() throws {
        presenter.onLaunchEvent(try link("keyoku://study"))
        #expect(router.shown.isEmpty)

        interactor.decks = [DeckModel.mocks[0]]
        presenter.onDecksLoaded()
        presenter.onDecksLoaded()
        #expect(router.shown == ["practice"])
    }

    @Test("A tap is forgotten when decks take too long")
    func expires() throws {
        presenter.onLaunchEvent(try link("keyoku://study"))
        interactor.decks = [DeckModel.mocks[0]]
        presenter.onDecksLoaded(at: Date().addingTimeInterval(60))
        #expect(router.shown.isEmpty)
    }

    @Test("Creating a deck doesn't wait for decks")
    func createIsImmediate() throws {
        presenter.onLaunchEvent(try link("keyoku://create"))
        let quickAction = Notification(name: .quickAction, userInfo: ["action_type": "com.keyoku.create"])
        presenter.onLaunchEvent(LaunchEvent(source: .quickAction(quickAction)))
        #expect(router.shown == ["create", "create"])
    }
}
