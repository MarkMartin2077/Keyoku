//
//  StudyFeatureTests.swift
//  KeyokuUnitTests
//

// Tests for what's due, the Study Now queue, matching missed quiz questions to cards,
// editing source text, and scanning notes.

import Testing
@testable import Keyoku
import Foundation
import CoreImage
import ImageIO
import UIKit
import UniformTypeIdentifiers

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func card(_ id: String, dueInDays days: Double? = nil, isLearned: Bool = false, question: String = "Q", answer: String = "A") -> FlashcardModel {
    FlashcardModel(
        flashcardId: id,
        question: question,
        answer: answer,
        deckId: "deck",
        isLearned: isLearned,
        dueDate: days.map { now.addingTimeInterval($0 * 86_400) }
    )
}

private func deck(_ cards: [FlashcardModel], sourceText: String = "") -> DeckModel {
    DeckModel(deckId: "deck", name: "Deck", sourceText: sourceText, flashcards: cards)
}

@Suite("Study queue")
struct StudyQueueTests {

    @Test("Due cards come first, most overdue leading, then new cards")
    func order() {
        let queue = StudyQueue(
            decks: [deck([card("new"), card("later", dueInDays: 2), card("due1", dueInDays: -1), card("due3", dueInDays: -3)])],
            now: now
        )
        #expect(queue.cards.map(\.id) == ["due3", "due1", "new"])
        #expect(queue.dueCount == 2)
        #expect(queue.newCount == 1)
        #expect(queue.nextReviewDate == now.addingTimeInterval(2 * 86_400))
    }

    @Test("A session is capped, but the counts cover everything")
    func cap() {
        let queue = StudyQueue(decks: [deck((0..<30).map { card("\($0)") })], now: now)
        #expect(queue.cards.count == 20)
        #expect(queue.newCount == 30)
    }

    @Test("Nothing to study when every card is scheduled for later")
    func empty() {
        #expect(StudyQueue(decks: [deck([card("later", dueInDays: 1, isLearned: true)])], now: now).isEmpty)
    }

    @Test("A never-studied card is new, not due, and a learned card without a date is due")
    func dueDefinition() {
        #expect(!card("new").isDue(at: now))
        #expect(card("new").isNew)
        #expect(card("legacy", isLearned: true).isDue(at: now))
        #expect(!card("legacy", isLearned: true).isNew)
        #expect(card("now", dueInDays: 0).isDue(at: now))
    }
}

@Suite("Quiz card matcher")
struct QuizCardMatcherTests {

    private let cards = [
        card("atp", question: "What molecule do mitochondria produce?", answer: "ATP"),
        card("photo", question: "Where does photosynthesis take place?", answer: "In the chloroplasts"),
        card("war", question: "When did World War II end?", answer: "1945")
    ]

    private func question(_ text: String, _ answer: String) -> QuizQuestionModel {
        QuizQuestionModel(question: text, correctAnswer: answer, wrongAnswers: ["x", "y", "z"], explanation: "")
    }

    @Test("Finds the card that covers a differently worded question")
    func match() {
        let result = QuizCardMatcher.cardIds(for: [
            question("Which molecule is produced by the mitochondria?", "ATP"),
            question("In which year did World War II end?", "1945")
        ], in: cards)
        #expect(result == ["atp", "war"])
    }

    @Test("Shared answer or shared topic alone isn't a match")
    func noMatch() {
        #expect(QuizCardMatcher.cardIds(for: [question("Which nucleotide powers muscle contraction?", "ATP")], in: cards).isEmpty)
        #expect(QuizCardMatcher.cardIds(for: [question("When did World War II begin?", "1939")], in: cards).isEmpty)
    }

    @Test("Two equally good cards match neither")
    func tie() {
        let twins = [cards[0], card("copy", question: "What molecule do mitochondria produce?", answer: "ATP")]
        #expect(QuizCardMatcher.cardIds(for: [question("What do mitochondria produce?", "ATP")], in: twins).isEmpty)
    }

    @Test("Works for languages without spaces between words")
    func japanese() {
        let deck = [card("tokyo", question: "日本の首都はどこですか", answer: "東京"), card("fuji", question: "日本で一番高い山は何ですか", answer: "富士山")]
        #expect(QuizCardMatcher.cardIds(for: [question("日本の首都は何ですか", "東京")], in: deck) == ["tokyo"])
    }
}

@Suite("FlashcardManager — Reviewing cards sooner")
@MainActor
struct MakeCardsDueTests {

    @Test("Only a scheduled card's review date moves")
    func movesDate() throws {
        let scheduled = FlashcardModel(
            flashcardId: "later", question: "Q", answer: "A", deckId: "deck", isLearned: true,
            repetitions: 3, interval: 12, easeFactor: 2.3, dueDate: .now.addingTimeInterval(864_000), stillLearningCount: 1
        )
        let mockLog = MockLogService()
        let manager = FlashcardManager(
            services: MockFlashcardServices(decks: [deck([scheduled, card("new")])]),
            logManager: LogManager(services: [mockLog])
        )
        manager.loadDecks()

        let count = try manager.makeCardsDue(ids: ["later", "new"], inDeckId: "deck")

        let cards = try #require(manager.getDeck(id: "deck")).flashcards
        let moved = try #require(cards.first { $0.id == "later" })
        #expect(count == 1)
        #expect(moved.isDue)
        #expect(moved.repetitions == 3)
        #expect(moved.interval == 12)
        #expect(moved.easeFactor == 2.3)
        #expect(moved.isLearned)
        #expect(cards.first { $0.id == "new" }?.isNew == true)
        #expect(mockLog.hasEvent(named: "FlashcardMan_MakeCardsDue"))
    }
}

// MARK: - Source Text

@MainActor
private final class MockSourceTextInteractor: SourceTextInteractor {
    let mockLog = MockLogService()
    var isPremium = true
    let minQuizSourceLength = 50
    var stored: DeckModel
    var scanError: Error?

    init(deck: DeckModel) { stored = deck }

    func getDeck(id: String) -> DeckModel? { stored }
    func updateDeck(_ deck: DeckModel) throws { stored = deck }
    func extractPDFText(from url: URL) async throws -> (text: String, pageCount: Int) { ("PDF text", 1) }
    func recognizeText(in pages: [Data]) async throws -> String {
        if let scanError { throw scanError }
        return "scanned"
    }
    func trackEvent(eventName: String, parameters: [String: Any]?, type: LogType) { }
    func trackEvent(event: AnyLoggableEvent) { mockLog.trackEvent(event: event) }
    func trackEvent(event: LoggableEvent) { mockLog.trackEvent(event: event) }
    func trackScreenEvent(event: LoggableEvent) { mockLog.trackScreenView(event: event) }
    func playHaptic(option: HapticOption) { }
}

@MainActor
private final class MockSourceTextRouter: SourceTextRouter {
    var router: AnyRouter { fatalError("router not accessed in these tests") }
    private(set) var dismissCount = 0
    private(set) var discardAlertCount = 0
    private(set) var paywallSource: String?

    func showPaywallView(delegate: PaywallDelegate) { paywallSource = delegate.source }
    func showDiscardSourceTextAlert(onDiscardPressed: @escaping @MainActor @Sendable () -> Void) { discardAlertCount += 1 }
    func showSimpleAlert(title: String, subtitle: String?) { }
    func dismissScreen() { dismissCount += 1 }
}

@Suite("Source text screen")
@MainActor
struct SourceTextPresenterTests {

    private struct Screen {
        let presenter: SourceTextPresenter
        let interactor: MockSourceTextInteractor
        let router: MockSourceTextRouter
    }

    private func makeScreen(sourceText: String) -> Screen {
        let deck = deck([card("a", dueInDays: 3)], sourceText: sourceText)
        let interactor = MockSourceTextInteractor(deck: deck)
        let router = MockSourceTextRouter()
        return Screen(
            presenter: SourceTextPresenter(interactor: interactor, router: router, deck: deck),
            interactor: interactor,
            router: router
        )
    }

    @Test("Adding enough text makes a hand-made deck ready for a quiz, and keeps its cards")
    func save() {
        let screen = makeScreen(sourceText: "")
        let presenter = screen.presenter
        let interactor = screen.interactor
        let router = screen.router
        #expect(!presenter.isLongEnoughForQuiz)
        #expect(!presenter.canSave)

        presenter.draft = String(repeating: "word ", count: 12)
        #expect(presenter.isLongEnoughForQuiz)
        presenter.onSavePressed()

        #expect(interactor.stored.sourceText.count == 59)
        #expect(interactor.stored.flashcards.map(\.id) == ["a"])
        #expect(router.dismissCount == 1)
        #expect(interactor.mockLog.hasEvent(named: "SourceTextView_Save_Success"))
    }

    @Test("Scanned text is added after the existing text")
    func scanAppends() async {
        let screen = makeScreen(sourceText: "typed")
        let presenter = screen.presenter
        let interactor = screen.interactor
        await presenter.addText { try await interactor.recognizeText(in: [Data()]) }
        #expect(presenter.draft.hasPrefix("typed"))
        #expect(presenter.draft.hasSuffix("scanned"))
        #expect(presenter.canSave)
    }

    @Test("A failed scan keeps the text and explains the problem")
    func scanFails() async {
        let screen = makeScreen(sourceText: "typed")
        let presenter = screen.presenter
        let interactor = screen.interactor
        interactor.scanError = TextScanError.noText
        await presenter.addText { try await interactor.recognizeText(in: [Data()]) }
        #expect(presenter.draft == "typed")
        #expect(presenter.errorMessage == TextScanError.noText.errorDescription)
    }

    @Test("Cancel only asks when there are changes")
    func cancel() {
        let screen = makeScreen(sourceText: "typed")
        let presenter = screen.presenter
        let router = screen.router
        presenter.draft = "changed"
        presenter.onCancelPressed()
        #expect(router.discardAlertCount == 1)
        #expect(router.dismissCount == 0)

        presenter.draft = "typed"
        presenter.onCancelPressed()
        #expect(router.dismissCount == 1)
    }
}

@Suite("TextScanManager")
@MainActor
struct TextScanManagerTests {

    @Test("Joins pages in order and tracks events")
    func joins() async throws {
        let mockLog = MockLogService()
        let manager = TextScanManager(service: MockTextScanService(text: " page \n"), logManager: LogManager(services: [mockLog]))
        #expect(try await manager.recognizeText(in: [Data(), Data()]) == "page\n\npage")
        #expect(mockLog.hasEvent(named: "TextScanMan_Scan_Start"))
        #expect(mockLog.hasEvent(named: "TextScanMan_Scan_Success"))
    }

    @Test("Blank pages throw")
    func blank() async {
        let manager = TextScanManager(service: MockTextScanService(text: " "))
        await #expect(throws: TextScanError.noText) { try await manager.recognizeText(in: [Data()]) }
    }
}

@Suite("Reading text from a real image")
struct ProdTextScanServiceTests {

    @Test("Reads a page, whichever way up the photo was stored", arguments: [CGImagePropertyOrientation.up, .right, .down])
    func readsPage(orientation: CGImagePropertyOrientation) async throws {
        let text = try await ProdTextScanService().recognizeText(in: try photo(orientation: orientation))
        #expect(text.contains("Mitochondria"))
        #expect(text.contains("chloroplasts"))
    }

    /// A page of notes, stored turned the way a camera would, with the orientation tag that says how to turn it back.
    private func photo(orientation: CGImagePropertyOrientation) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let page = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 1400), format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1000, height: 1400))
            let notes = "Mitochondria release energy from glucose.\n\nPlant cells also have chloroplasts, which capture light."
            (notes as NSString).draw(
                in: CGRect(x: 80, y: 120, width: 840, height: 1100),
                withAttributes: [.font: UIFont.systemFont(ofSize: 48), .foregroundColor: UIColor.black]
            )
        }
        let upright = try #require(CIImage(image: page))
        let undo: CGImagePropertyOrientation = orientation == .right ? .left : orientation
        let turned = upright.oriented(undo)
        let stored = try #require(CIContext().createCGImage(turned, from: turned.extent))

        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, stored, [kCGImagePropertyOrientation: orientation.rawValue] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }
}

// MARK: - Widget

@Suite("Widget data")
@MainActor
struct WidgetDataTests {

    @Test("The due count grows as cards come due, without the app running")
    func dueCountOverTime() {
        let data = WidgetDataBridge.widgetData(for: [
            deck([card("new"), card("legacy", isLearned: true), card("due", dueInDays: -1), card("soon", dueInDays: 0.1), card("later", dueInDays: 5)])
        ])
        #expect(data.dueCount(at: now) == 2)
        #expect(data.dueCount(at: now.addingTimeInterval(86_400)) == 3)
        #expect(data.newCardCount == 1)

        let refreshes = data.refreshDates(from: now)
        #expect(refreshes.count == 2)
        #expect(refreshes.last.map { data.dueCount(at: $0) } == 3)
    }

    @Test("Every change to the decks reaches the widget, and signing out clears it")
    func deckChanges() throws {
        var updates: [Int] = []
        let manager = FlashcardManager(services: MockFlashcardServices(decks: []), onDecksChanged: { updates.append($0.count) })
        try manager.createDeck(name: "A", sourceText: "")
        manager.signOut()
        #expect(updates == [1, 0])
    }
}
