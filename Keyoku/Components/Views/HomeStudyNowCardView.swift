//
//  HomeStudyNowCardView.swift
//  Keyoku
//

import SwiftUI
import SwiftfulUI

/// The main action on Home: starts a session, or says when the next review is.
struct HomeStudyNowCardView: View {

    let dueCount: Int
    let newCount: Int
    let sessionCount: Int
    let nextReviewDate: Date?
    let onStudyPressed: (() -> Void)?

    private var summary: String {
        let due = dueCount > 0 ? String(localized: "\(dueCount) due") : nil
        let new = newCount > 0 ? String(localized: "\(newCount) new") : nil
        return [due, new].compactMap { $0 }.joined(separator: " · ")
    }

    private var caughtUpDetail: String {
        guard let nextReviewDate else {
            return String(localized: "Add cards to a deck to start studying.")
        }
        let day = nextReviewDate.formatted(Date.RelativeFormatStyle(presentation: .named, unitsStyle: .wide))
        return String(localized: "Your next review is \(day).")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if sessionCount > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ready to study")
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Label("Study \(sessionCount) \(sessionCount == 1 ? "Card" : "Cards")", systemImage: "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Color.accentColor, in: .rect(cornerRadius: 14))
                    .anyButton(.press) {
                        onStudyPressed?()
                    }
                    .accessibilityLabel("Study now, \(sessionCount) \(sessionCount == 1 ? "card" : "cards")")
                    .accessibilityIdentifier("StudyNowButton")
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("You're all caught up")
                            .font(.headline)
                        Text(caughtUpDetail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
    }
}

#Preview("Due and New") {
    HomeStudyNowCardView(dueCount: 4, newCount: 18, sessionCount: 20, nextReviewDate: nil, onStudyPressed: { })
        .padding()
}

#Preview("One Card") {
    HomeStudyNowCardView(dueCount: 1, newCount: 0, sessionCount: 1, nextReviewDate: nil, onStudyPressed: { })
        .padding()
}

#Preview("Caught Up") {
    HomeStudyNowCardView(dueCount: 0, newCount: 0, sessionCount: 0, nextReviewDate: .now.addingTimeInterval(86400), onStudyPressed: nil)
        .padding()
}

#Preview("No Cards") {
    HomeStudyNowCardView(dueCount: 0, newCount: 0, sessionCount: 0, nextReviewDate: nil, onStudyPressed: nil)
        .padding()
}
