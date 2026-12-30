//
//  DeckDetailView+CardStatus.swift
//  Keyoku
//

import SwiftUI

extension DeckDetailView {

    /// Returns an SRS status indicator for a flashcard row.
    ///
    /// - Due (`dueDate <= now`): orange `clock.badge.exclamationmark.fill` icon.
    /// - Scheduled (`dueDate > now`): muted `Xd` countdown in calendar days.
    /// - New (`dueDate == nil`): empty — no indicator shown.
    @ViewBuilder
    func cardStatusBadge(for flashcard: FlashcardModel) -> some View {
        if let dueDate = flashcard.dueDate {
            if flashcard.isDue {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                    .accessibilityHidden(true)
            } else {
                let todayStart = Calendar.current.startOfDay(for: .now)
                let dueStart = Calendar.current.startOfDay(for: dueDate)
                let days = max(1, Calendar.current.dateComponents([.day], from: todayStart, to: dueStart).day ?? 1)
                Text("\(days)d")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                    .accessibilityHidden(true)
            }
        }
    }

    /// Builds an accessibility label for a flashcard row including question, answer,
    /// learned status, and SRS scheduling state so VoiceOver users get the same
    /// information as sighted users.
    func cardAccessibilityLabel(for flashcard: FlashcardModel) -> String {
        var label = "Question: \(flashcard.question), Answer: \(flashcard.answer)"
        if flashcard.isLearned { label += ", learned" }
        if let dueDate = flashcard.dueDate {
            if dueDate <= Date() {
                label += ", review due"
            } else {
                let todayStart = Calendar.current.startOfDay(for: .now)
                let dueStart = Calendar.current.startOfDay(for: dueDate)
                let days = max(1, Calendar.current.dateComponents([.day], from: todayStart, to: dueStart).day ?? 1)
                label += ", review in \(days) day\(days == 1 ? "" : "s")"
            }
        }
        return label
    }
}
