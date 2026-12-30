import SwiftUI
import SwiftfulUI

struct HomeDelegate {
    var eventParameters: [String: Any]? {
        nil
    }
}

struct HomeView: View {

    @State var presenter: HomePresenter
    let delegate: HomeDelegate
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.launchEvent) private var launchEvent

    private var deckCardWidth: CGFloat { sizeClass == .regular ? 200 : 150 }
    private var deckCardHeight: CGFloat { sizeClass == .regular ? 150 : 120 }

    private var showDevSettingsButton: Bool {
        #if DEV || MOCK
        return true
        #else
        return false
        #endif
    }

    var body: some View {
        Group {
            if presenter.decks.isEmpty {
                emptyStateView
            } else {
                populatedScrollView
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if showDevSettingsButton {
                    devSettingsButton
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button("New Deck", systemImage: "plus") {
                    presenter.onCreatePressed()
                }
                .buttonStyle(.glassProminent)
                .accessibilityLabel("Create new deck")
                .accessibilityIdentifier("CreateNewButton")
            }
        }
        .onFirstAppear {
            presenter.onFirstAppear(delegate: delegate)
        }
        .onAppear {
            presenter.onViewAppear(delegate: delegate)
        }
        .onDisappear {
            presenter.onViewDisappear(delegate: delegate)
        }
        .onChange(of: launchEvent.wrappedValue, initial: true) { _, event in
            guard let event else { return }
            launchEvent.wrappedValue = nil
            presenter.onLaunchEvent(event)
        }
        .onChange(of: presenter.decks.isEmpty) {
            presenter.onDecksLoaded()
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 0) {
            if let greeting = presenter.greeting {
                Text(greeting)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.top, 8)
            }

            Spacer()

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 96, height: 96)

                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 40))
                        .foregroundStyle(.accent)
                }

                VStack(spacing: 8) {
                    Text("Create your first deck")
                        .font(.title2)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)

                    Text("Paste any text and Keyoku will generate flashcards for you instantly.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Button {
                    presenter.onCreatePressed()
                } label: {
                    Text("Create Deck")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.horizontal, 40)
                .accessibilityIdentifier("CreateNewButton")
            }
            .padding(.horizontal)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Populated View

    private var populatedScrollView: some View {
        ScrollView {
            VStack(spacing: 20) {
                if presenter.greeting != nil {
                    heroSection
                }
                studyNowSection
                recentDecksSection
                if presenter.useCompactPracticeLayout {
                    if presenter.hasDueDecks || presenter.hasStillLearningCards {
                        HomePracticeCompactSectionView(
                            dueCount: presenter.totalDueCardCount,
                            hasDue: presenter.hasDueDecks,
                            stillLearningCount: presenter.stillLearningTotalCount,
                            hasStillLearning: presenter.hasStillLearningCards,
                            onDueTapped: { presenter.onReviewDuePressed() },
                            onStillLearningTapped: { presenter.onStillLearningPressed() }
                        )
                    }
                } else {
                    if presenter.hasDueDecks {
                        HomeReviewDueSectionView(
                            decks: presenter.dueDecks,
                            onDeckPressed: { presenter.onDueForReviewDeckPressed(deck: $0) },
                            onInfoPressed: { presenter.onReviewDueInfoPressed() }
                        )
                    }
                    if presenter.hasStillLearningCards {
                        HomeStillLearningSectionView(
                            cardCount: presenter.stillLearningTotalCount,
                            deckCount: presenter.stillLearningDeckCount,
                            onPressed: { presenter.onStillLearningPressed() },
                            onInfoPressed: { presenter.onStillLearningInfoPressed() }
                        )
                    }
                }
            }
            .padding()
        }
    }

    // MARK: - Hero Section

    @ViewBuilder
    private var heroSection: some View {
        if let greeting = presenter.greeting {
            Text(greeting)
                .font(.largeTitle)
                .fontWeight(.bold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Study Now

    @ViewBuilder
    private var studyNowSection: some View {
        let queue = presenter.studyQueue
        HomeStudyNowCardView(
            dueCount: queue.dueCount,
            newCount: queue.newCount,
            sessionCount: queue.cards.count,
            nextReviewDate: queue.nextReviewDate,
            onStudyPressed: { presenter.onStudyNowPressed() }
        )
    }

    // MARK: - Recent Decks Section

    private var recentDecksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { recentDecksHeader }
                VStack(alignment: .leading, spacing: 4) { recentDecksHeader }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(presenter.recentDecks) { deck in
                        deckCard(deck: deck)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
        }
    }

    @ViewBuilder
    private var recentDecksHeader: some View {
        Text("Recent Decks")
            .font(.title3)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)

        Text("View All")
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundStyle(.accent)
            .anyButton(.press) {
                presenter.onViewAllDecksPressed()
            }
            .accessibilityLabel("View all decks")
    }

    private func deckCard(deck: DeckModel) -> some View {
        let dueCount = deck.dueCount
        let cardCount = "\(deck.flashcards.count) \(deck.flashcards.count == 1 ? "card" : "cards")"
        let badge = dueCount > 0 ? "\(dueCount) due" : nil

        return DeckTileView(
            name: deck.name,
            color: deck.color.color,
            imageUrl: deck.displayImageUrlString,
            detail: cardCount,
            badge: badge,
            width: deckCardWidth,
            minHeight: deckCardHeight,
            accessibilityLabel: [deck.name, cardCount, badge].compactMap { $0 }.joined(separator: ", "),
            accessibilityHint: "Opens deck",
            onTap: { presenter.onDeckPressed(deck: deck) }
        )
    }

    // MARK: - Dev Settings

    private var devSettingsButton: some View {
        Text("DEV")
            .foregroundStyle(.white)
            .font(.callout)
            .bold()
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.accent)
            .cornerRadius(12)
            .accessibilityLabel("Developer settings")
            .anyButton(.press) {
                presenter.onDevSettingsPressed()
            }
    }

}

#Preview {
    let container = DevPreview.shared.container()
    let interactor = CoreInteractor(container: container)
    let builder = CoreBuilder(interactor: interactor)
    let delegate = HomeDelegate()

    return RouterView { router in
        builder.homeView(router: router, delegate: delegate)
    }
}

extension CoreBuilder {

    func homeView(router: AnyRouter, delegate: HomeDelegate) -> some View {
        HomeView(
            presenter: HomePresenter(
                interactor: interactor,
                router: CoreRouter(router: router, builder: self)
            ),
            delegate: delegate
        )
    }

}

extension CoreRouter {

    func showHomeView(delegate: HomeDelegate) {
        router.showScreen(.push) { router in
            builder.homeView(router: router, delegate: delegate)
        }
    }

    func showCrossDeckPracticeView(session: StudySession, decks: [DeckModel]) {
        let delegate = PracticeDelegate(session: session, decks: decks)
        router.showScreen(.fullScreenCover) { router in
            builder.crossDeckPracticeView(router: router, delegate: delegate)
        }
    }

}
