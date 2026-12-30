//
//  QuizCardMatcher.swift
//  Keyoku
//

import Foundation
import NaturalLanguage

/// Finds the card a quiz question covers by comparing their words (ADR 0004).
///
/// Quiz questions don't record which card they test, so this only answers when one card is a clear
/// match. No match is a normal result: most of a deck's source text may not be on any card.
enum QuizCardMatcher {

    /// How much of the correct answer has to appear on the card.
    static let minimumAnswerOverlap = 0.6
    /// How much of the question has to appear on the card.
    static let minimumQuestionOverlap = 0.5

    static func cardIds(for questions: [QuizQuestionModel], in cards: [FlashcardModel]) -> Set<String> {
        guard !questions.isEmpty, !cards.isEmpty else { return [] }
        let cardWords = cards.map { (id: $0.flashcardId, words: keyWords(in: [$0.question, $0.answer])) }
        return Set(questions.compactMap { bestMatch(for: $0, in: cardWords) })
    }

    private static func bestMatch(for question: QuizQuestionModel, in cards: [(id: String, words: Set<String>)]) -> String? {
        let answerWords = keyWords(in: [question.correctAnswer])
        let questionWords = keyWords(in: [question.question])
        guard !answerWords.isEmpty, !questionWords.isEmpty else { return nil }

        let matches = cards.compactMap { card -> (id: String, score: Double)? in
            let answerOverlap = overlap(of: answerWords, with: card.words)
            let questionOverlap = overlap(of: questionWords, with: card.words)
            guard answerOverlap >= minimumAnswerOverlap, questionOverlap >= minimumQuestionOverlap else { return nil }
            return (card.id, answerOverlap + questionOverlap)
        }

        guard let best = matches.max(by: { $0.score < $1.score }) else { return nil }
        // Two equally good cards mean neither is a clear match.
        guard matches.filter({ $0.score == best.score }).count == 1 else { return nil }
        return best.id
    }

    private static func overlap(of words: Set<String>, with cardWords: Set<String>) -> Double {
        Double(words.intersection(cardWords).count) / Double(words.count)
    }

    /// English words that say nothing about the topic. The tagger drops most of these itself, but its
    /// language data isn't on every device.
    private static let fillerWords: Set<String> = [
        "a", "an", "the", "of", "in", "on", "at", "to", "by", "for", "from", "with", "and", "or", "as", "that", "this", "it", "its",
        "what", "which", "who", "when", "where", "why", "how", "is", "are", "was", "were", "be", "do", "does", "did"
    ]

    /// The words that carry meaning, in their base form, so "The mitochondria produce" matches "mitochondria produces".
    /// Languages the tagger doesn't know keep every word as written.
    static func keyWords(in texts: [String]) -> Set<String> {
        let fillerClasses: Set<NLTag> = [.determiner, .preposition, .pronoun, .conjunction, .particle]
        let tagger = NLTagger(tagSchemes: [.lexicalClass, .lemma])
        var words: Set<String> = []

        for text in texts {
            tagger.string = text
            let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation]
            tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .lexicalClass, options: options) { tag, range in
                if let tag, fillerClasses.contains(tag) { return true }
                let lemma = tagger.tag(at: range.lowerBound, unit: .word, scheme: .lemma).0?.rawValue
                let word = lemma.flatMap { $0.isEmpty ? nil : $0 } ?? String(text[range])
                let folded = word.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
                if !fillerWords.contains(folded) { words.insert(stem(folded)) }
                return true
            }
        }
        return words
    }

    /// Drops common English endings, so "produced" and "produce" match on devices without base forms.
    private static func stem(_ word: String) -> String {
        for ending in ["ing", "ed", "es", "s", "e"] where word.hasSuffix(ending) && word.count - ending.count >= 4 {
            return String(word.dropLast(ending.count))
        }
        return word
    }
}
