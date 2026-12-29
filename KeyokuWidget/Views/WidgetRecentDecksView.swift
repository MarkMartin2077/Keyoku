//
//  WidgetRecentDecksView.swift
//  KeyokuWidget
//

import SwiftUI
import WidgetKit

struct WidgetRecentDecksView: View {
    let decks: [WidgetDeckItem]

    var body: some View {
        if !decks.isEmpty {
            VStack(spacing: 8) {
                ForEach(decks) { deck in
                    if let url = WidgetLink.deck(id: deck.id) {
                        Link(destination: url) {
                            row(deck)
                        }
                    }
                }
            }
        }
    }

    private func row(_ deck: WidgetDeckItem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(deck.name)
                .font(.subheadline.weight(.semibold))
            Text("^[\(deck.cardCount) card](inflect: true)")
                .font(.caption)
                .opacity(0.85)
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(deck.color.color, in: ContainerRelativeShape())
        .accessibilityElement(children: .combine)
    }
}
