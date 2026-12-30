//
//  GibberishDetector.swift
//  Keyoku
//

import NaturalLanguage

/// Returns true if the text is likely gibberish and should not be sent to the model.
///
/// It leans towards letting text through: a wrong "no" costs one model call, and a wrong "yes"
/// tells someone their real notes can't be read. Checks (in order):
/// 1. Enough tokens but almost all identical = repetitive gibberish.
/// 2. Long Latin-script text with almost no whitespace = one big run of characters.
/// 3. No common words or dictionary words in a substantial Latin-script block = keyboard mash.
func looksLikeGibberish(_ text: String) -> Bool {
    // Any long text repeats its common words, so a sample keeps length out of the repetition check.
    let words = text.split(maxSplits: 400, whereSeparator: \.isWhitespace).prefix(400).map { $0.lowercased() }
    let uniqueWords = Set(words)
    let uniqueRatio = Double(uniqueWords.count) / Double(max(1, words.count))
    if words.count >= 5 && uniqueRatio < 0.25 {
        return true
    }

    // The rest relies on spaces and known words, which don't carry over to scripts such as Japanese or Cyrillic.
    guard text.count > 200, isMostlyLatin(text) else { return false }
    if words.count < 5 {
        return true
    }
    return uniqueWords.isDisjoint(with: commonWords) && !hasDictionaryWords(uniqueWords)
}

/// Short words that ordinary prose can't avoid, for the Latin-script languages Apple Intelligence supports.
private let commonWords: Set<String> = [
    "the", "a", "an", "in", "is", "it", "of", "to", "and", "or", "on", "be", "are", "was", "for", "this", "that", "with", "not",
    "have", "as", "at", "by", "from", "we", "he", "she", "you", "they",
    "el", "la", "los", "las", "de", "del", "que", "en", "un", "una", "es", "por", "con", "para", "se", "su",
    "le", "les", "des", "du", "et", "est", "une", "dans", "qui", "pour", "sur", "pas", "au",
    "der", "die", "das", "und", "ist", "ein", "eine", "den", "von", "zu", "mit", "auf", "nicht",
    "il", "di", "che", "per", "sono", "non", "della", "nel", "si",
    "do", "da", "os", "um", "uma", "em", "não", "com", "dos",
    "het", "een", "van", "zijn", "op", "voor", "met",
    "och", "att", "det", "som", "är", "og", "er", "til", "av", "på",
    "ve", "bir", "bu", "için", "ile", "và", "là", "của", "các", "không", "được"
]

private func isMostlyLatin(_ text: String) -> Bool {
    let letters = text.unicodeScalars.prefix(2_000).filter(\.properties.isAlphabetic)
    // Latin letters, including accented and Vietnamese ones.
    let latinCount = letters.filter { $0.value < 0x250 || (0x1E00...0x1EFF).contains($0.value) }.count
    return latinCount * 2 >= letters.count
}

/// A vocabulary list has no common words, but its entries are real words in some language.
private func hasDictionaryWords(_ words: Set<String>) -> Bool {
    let candidates = words.filter { $0.count >= 3 }
    guard !candidates.isEmpty else { return false }
    return [NLLanguage.english, .spanish, .french, .german, .italian, .portuguese].contains { language in
        guard let dictionary = NLEmbedding.wordEmbedding(for: language) else { return false }
        let knownCount = candidates.filter(dictionary.contains).count
        return Double(knownCount) / Double(candidates.count) >= 0.3
    }
}
