//
//  FlashcardView.swift
//  Keyoku
//
//  Created by Mark Martin on 2/10/26.
//

import SwiftUI

struct FlashcardView: View {

    let question: String
    let answer: String
    var accentColor: Color = .blue

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingAnswer = false

    /// With Reduce Motion on, the sides cross-fade in place and nothing needs mirroring back.
    private var isTurnedOver: Bool {
        showingAnswer && !reduceMotion
    }

    private var mirrorScale: CGFloat {
        isTurnedOver ? -1 : 1
    }

    var body: some View {
        cardContent
            .rotation3DEffect(
                .degrees(isTurnedOver ? 180 : 0),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.5
            )
            .simultaneousGesture(
                TapGesture()
                    .onEnded { flip() }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(showingAnswer ? "Answer: \(answer)" : "Question: \(question)")
            .accessibilityHint("Shows the \(showingAnswer ? "question" : "answer")")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { flip() }
            .onChange(of: question) {
                showingAnswer = false
            }
    }

    private func flip() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.7)) {
            showingAnswer.toggle()
        }
    }

    private var cardContent: some View {
        ZStack {
            // Card background
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: accentColor.opacity(0.2), radius: 10, y: 5)
                .overlay {
                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(
                            LinearGradient(
                                colors: [accentColor.opacity(0.5), accentColor.opacity(0.2)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                }

            // Card content
            VStack(spacing: 16) {
                Text(showingAnswer ? "Answer" : "Question")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background((showingAnswer ? Color.green : accentColor).opacity(0.2), in: .capsule)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                ViewThatFits(in: .vertical) {
                    cardText
                    ScrollView(.vertical) { cardText }
                }
                .frame(maxHeight: .infinity)

                HStack(spacing: 4) {
                    Image(systemName: "hand.tap")
                    Text("Tap to flip")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .scaleEffect(x: mirrorScale, y: 1)
            .padding(24)
        }
    }

    private var cardText: some View {
        Text(showingAnswer ? answer : question)
            .font(.title3)
            .fontWeight(showingAnswer ? .regular : .bold)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}

#Preview("Question") {
    FlashcardView(
        question: "What is the capital of Japan?",
        answer: "Tokyo",
        accentColor: .blue
    )
}

#Preview("With Long Text") {
    FlashcardView(
        question: "Explain the process of photosynthesis and why it's important for life on Earth.",
        answer: "Photosynthesis is the process by which plants convert sunlight, water, and carbon dioxide into glucose and oxygen. It's essential because it produces oxygen for breathing and forms the base of most food chains.",
        accentColor: .green
    )
}
