//
//  WidgetStudySummaryView.swift
//  KeyokuWidget
//

import SwiftUI
import WidgetKit

/// The number that matters right now: cards due, or new cards when nothing is due.
struct WidgetStudySummaryView: View {
    let entry: KeyokuWidgetEntry

    private var newCount: Int {
        entry.data.newCardCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Keyoku", systemImage: "rectangle.stack.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(maxHeight: .infinity, alignment: .top)

            if entry.data.deckCount == 0 {
                message("No decks yet", detail: "Tap to create one")
            } else if entry.dueCount > 0 {
                count(entry.dueCount, label: entry.dueCount == 1 ? "card due" : "cards due")
            } else if newCount > 0 {
                count(newCount, label: newCount == 1 ? "new card" : "new cards")
            } else {
                message("All caught up", detail: "Nothing due right now")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func count(_ value: Int, label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value, format: .number)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .widgetAccentable()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }

    private func message(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .minimumScaleFactor(0.8)
    }
}

struct LockScreenWidgetView: View {
    let dueCount: Int

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.caption2)
                Text(dueCount, format: .number)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            .padding(6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dueCount == 1 ? "1 card due" : "\(dueCount) cards due")
    }
}
