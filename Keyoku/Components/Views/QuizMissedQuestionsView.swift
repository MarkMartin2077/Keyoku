//
//  QuizMissedQuestionsView.swift
//  Keyoku
//

import SwiftUI

/// Lists the questions missed in a quiz with their correct answers.
struct QuizMissedQuestionsView: View {

    struct Item: Identifiable, Equatable {
        let id: String
        let question: String
        let correctAnswer: String
    }

    let items: [Item]
    /// Cards covering these questions that are waiting in the next review.
    var reviewCardCount: Int = 0

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("To review")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                if reviewCardCount > 0 {
                    Label(
                        reviewCardCount == 1
                            ? String(localized: "1 matching card is ready in your next review.")
                            : String(localized: "\(reviewCardCount) matching cards are ready in your next review."),
                        systemImage: "arrow.trianglehead.clockwise"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("QuizReviewCardsLabel")
                }

                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.question)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(item.correctAnswer)
                            .font(.body.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(item.question) Correct answer: \(item.correctAnswer)")
                }
            }
        }
    }
}

#Preview("With matching cards") {
    QuizMissedQuestionsView(
        items: [
            .init(id: "1", question: "What does the mitochondria produce?", correctAnswer: "ATP"),
            .init(id: "2", question: "Where does photosynthesis happen?", correctAnswer: "In the chloroplast")
        ],
        reviewCardCount: 2
    )
    .padding()
}

#Preview("No matching cards") {
    QuizMissedQuestionsView(items: [.init(id: "1", question: "What does the mitochondria produce?", correctAnswer: "ATP")])
        .padding()
}

#Preview("Nothing missed") {
    QuizMissedQuestionsView(items: [])
}
