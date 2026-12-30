//
//  KeyokuWidgetEntryView.swift
//  KeyokuWidget
//
//  Created by Mark Martin on 2/12/26.
//

import SwiftUI
import WidgetKit

struct KeyokuWidgetEntryView: View {
    let entry: KeyokuWidgetEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            LockScreenWidgetView(dueCount: entry.dueCount)
                .widgetURL(WidgetLink.study)
        case .systemMedium:
            HStack(spacing: 16) {
                WidgetStudySummaryView(entry: entry)
                WidgetRecentDecksView(decks: Array(entry.data.recentDecks.prefix(2)))
            }
            .widgetURL(WidgetLink.main(for: entry.data))
        case .systemLarge:
            VStack(spacing: 16) {
                WidgetStudySummaryView(entry: entry)
                WidgetRecentDecksView(decks: entry.data.recentDecks)
            }
            .widgetURL(WidgetLink.main(for: entry.data))
        default:
            WidgetStudySummaryView(entry: entry)
                .widgetURL(WidgetLink.main(for: entry.data))
        }
    }
}

enum WidgetLink {
    static let study = URL(string: "keyoku://study")
    static let create = URL(string: "keyoku://create")

    static func deck(id: String) -> URL? {
        URL(string: "keyoku://deck")?.appending(queryItems: [URLQueryItem(name: "id", value: id)])
    }

    static func main(for data: WidgetData) -> URL? {
        data.deckCount == 0 ? create : study
    }
}
