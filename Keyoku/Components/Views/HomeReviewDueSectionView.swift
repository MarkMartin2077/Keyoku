//
//  HomeReviewDueSectionView.swift
//  Keyoku
//

import SwiftUI

struct HomeReviewDueSectionView: View {

    let decks: [DeckModel]
    let onDeckPressed: ((DeckModel) -> Void)?
    let onInfoPressed: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("Review Due")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                Image(systemName: "questionmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(.rect)
                    .padding(.vertical, -10)
                    .anyButton {
                        onInfoPressed?()
                    }
                    .accessibilityLabel("About Review Due")
            }

            if !decks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(decks) { deck in
                            dueDeckTile(deck: deck)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }

    private func dueDeckTile(deck: DeckModel) -> some View {
        let dueCount = deck.flashcards.filter { $0.isLearned && $0.isDue }.count

        return DeckTileView(
            name: deck.name,
            color: deck.color.color,
            badge: dueCount > 0 ? "\(dueCount) due" : nil,
            accessibilityLabel: "\(deck.name), \(dueCount) \(dueCount == 1 ? "card" : "cards") due for review",
            accessibilityHint: "Opens deck detail",
            onTap: { onDeckPressed?(deck) }
        )
    }
}

#Preview("With Due Decks") {
    HomeReviewDueSectionView(
        decks: DeckModel.mocks.filter { !$0.flashcards.filter { $0.isLearned }.isEmpty },
        onDeckPressed: { _ in },
        onInfoPressed: {}
    )
    .padding()
}

#Preview("No Decks") {
    HomeReviewDueSectionView(
        decks: [],
        onDeckPressed: nil,
        onInfoPressed: nil
    )
    .padding()
}
