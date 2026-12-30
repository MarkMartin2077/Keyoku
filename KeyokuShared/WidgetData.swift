//
//  WidgetData.swift
//  Keyoku
//
//  Created by Mark Martin on 2/12/26.
//

import Foundation

// MARK: - Shared Models

struct WidgetDeckItem: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let color: DeckColor
    let cardCount: Int
}

/// What the app leaves for the widget to show.
struct WidgetData: Codable, Equatable {
    let deckCount: Int
    let newCardCount: Int
    /// When each studied card is due, earliest first. The widget counts them itself,
    /// so its number keeps up as cards come due while the app is closed.
    let dueDates: [Date]
    let recentDecks: [WidgetDeckItem]

    static let empty = WidgetData(deckCount: 0, newCardCount: 0, dueDates: [], recentDecks: [])

    static let placeholder = WidgetData(
        deckCount: 3,
        newCardCount: 6,
        dueDates: Array(repeating: .distantPast, count: 12),
        recentDecks: [
            WidgetDeckItem(id: "p1", name: "Japanese Basics", color: .red, cardCount: 18),
            WidgetDeckItem(id: "p2", name: "Math Fundamentals", color: .blue, cardCount: 12),
            WidgetDeckItem(id: "p3", name: "History 101", color: .green, cardCount: 12)
        ]
    )

    func dueCount(at date: Date) -> Int {
        dueDates.prefix { $0 <= date }.count
    }

    /// The moments in the next day when the due count changes, rounded up to the hour, starting with now.
    func refreshDates(from now: Date) -> [Date] {
        let hour: TimeInterval = 3600
        let upcoming = dueDates
            .filter { $0 > now && $0 <= now.addingTimeInterval(24 * hour) }
            .map { Date(timeIntervalSinceReferenceDate: ($0.timeIntervalSinceReferenceDate / hour).rounded(.up) * hour) }
        return [now] + Set(upcoming).sorted()
    }
}

// MARK: - Data Store

enum WidgetDataStore {
    private static let suite = UserDefaults(suiteName: "group.com.markmartin89.Keyoku")

    /// Keeps the Mock, Development and App Store versions of the app apart on one device.
    private static let key: String = {
        let bundleId = Bundle.main.bundleIdentifier ?? ""
        return "widget_data_" + bundleId.replacing(".KeyokuWidget", with: "")
    }()

    /// Returns whether the stored data changed.
    static func save(_ data: WidgetData) -> Bool {
        guard data != load(), let encoded = try? JSONEncoder().encode(data) else { return false }
        suite?.set(encoded, forKey: key)
        return true
    }

    static func load() -> WidgetData {
        guard let data = suite?.data(forKey: key),
              let decoded = try? JSONDecoder().decode(WidgetData.self, from: data) else {
            return .empty
        }
        return decoded
    }
}
