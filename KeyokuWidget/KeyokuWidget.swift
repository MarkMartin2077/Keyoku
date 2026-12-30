//
//  KeyokuWidget.swift
//  KeyokuWidget
//

import SwiftUI
import WidgetKit

struct KeyokuWidgetEntry: TimelineEntry {
    let date: Date
    let data: WidgetData

    var dueCount: Int {
        data.dueCount(at: date)
    }
}

struct KeyokuTimelineProvider: TimelineProvider {

    func placeholder(in context: Context) -> KeyokuWidgetEntry {
        KeyokuWidgetEntry(date: .now, data: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (KeyokuWidgetEntry) -> Void) {
        let data = WidgetDataStore.load()
        // The widget gallery shows sample decks until there are real ones.
        let isSample = context.isPreview && data.deckCount == 0
        completion(KeyokuWidgetEntry(date: .now, data: isSample ? .placeholder : data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<KeyokuWidgetEntry>) -> Void) {
        let now = Date.now
        let data = WidgetDataStore.load()
        let entries = data.refreshDates(from: now).map { KeyokuWidgetEntry(date: $0, data: data) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(24 * 3600))))
    }
}

struct KeyokuStudyWidget: Widget {

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KeyokuStudyWidget", provider: KeyokuTimelineProvider()) { entry in
            KeyokuWidgetEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Study")
        .description("See how many cards are due and jump into a study session.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular])
    }
}

@main
struct KeyokuWidgetBundle: WidgetBundle {
    var body: some Widget {
        KeyokuStudyWidget()
    }
}

#Preview("Small", as: .systemSmall) {
    KeyokuStudyWidget()
} timeline: {
    KeyokuWidgetEntry(date: .now, data: .placeholder)
    KeyokuWidgetEntry(date: .now, data: .empty)
}

#Preview("Medium", as: .systemMedium) {
    KeyokuStudyWidget()
} timeline: {
    KeyokuWidgetEntry(date: .now, data: .placeholder)
    KeyokuWidgetEntry(date: .now, data: .empty)
}

#Preview("Large", as: .systemLarge) {
    KeyokuStudyWidget()
} timeline: {
    KeyokuWidgetEntry(date: .now, data: .placeholder)
}

#Preview("Lock Screen", as: .accessoryCircular) {
    KeyokuStudyWidget()
} timeline: {
    KeyokuWidgetEntry(date: .now, data: .placeholder)
}
