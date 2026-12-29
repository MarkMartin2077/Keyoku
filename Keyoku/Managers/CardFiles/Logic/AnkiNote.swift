//
//  AnkiNote.swift
//  Keyoku
//

import Foundation

/// Turns an Anki note's fields into plain-text cards.
enum AnkiNote {

    /// One card, or one per blank for a note with `{{c1::cloze}}` blanks. A note with nothing usable gives a single `nil`.
    static func cards(fields: [String]) -> [ImportedCard?] {
        guard let first = fields.first, first.contains("{{c") else {
            return [card(fields: fields, isHTML: true)]
        }
        let clozes = clozeCards(in: plainText(first))
        return clozes.isEmpty ? [card(fields: fields, isHTML: true)] : clozes
    }

    /// The first field is the question. The answer is the first field after it that has text.
    static func card(fields: [String], isHTML: Bool) -> ImportedCard? {
        guard let question = fields.first else { return nil }
        let answer = fields.dropFirst().lazy
            .map { cleaned($0, isHTML: isHTML) }
            .first { !$0.isEmpty }
        return card(question: question, answer: answer ?? "", isHTML: isHTML)
    }

    static func card(question: String, answer: String, isHTML: Bool) -> ImportedCard? {
        let question = cleaned(question, isHTML: isHTML)
        let answer = cleaned(answer, isHTML: isHTML)
        guard !question.isEmpty, !answer.isEmpty else { return nil }
        return ImportedCard(question: question, answer: answer)
    }

    private static func cleaned(_ field: String, isHTML: Bool) -> String {
        isHTML ? plainText(field) : field.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Cloze

    private static func clozeCards(in text: String) -> [ImportedCard?] {
        let blank = /\{\{c(\d+)::(.*?)(?:::(.*?))?\}\}/.dotMatchesNewlines()
        let numbers = Set(text.matches(of: blank).compactMap { Int($0.output.1) }).sorted()

        return numbers.map { number in
            var answers: [String] = []
            let question = text.replacing(blank) { match -> String in
                let hidden = String(match.output.2)
                guard Int(match.output.1) == number else { return hidden }
                answers.append(hidden)
                return "[" + (match.output.3.map(String.init) ?? "…") + "]"
            }
            return card(question: question, answer: answers.joined(separator: ", "), isHTML: false)
        }
    }

    // MARK: - HTML

    /// Keeps the text and line breaks of a field, and drops its markup, images and sounds.
    static func plainText(_ html: String) -> String {
        var text = html
            .replacing(/<(style|script)[^>]*>.*?<\/(style|script)>/.dotMatchesNewlines().ignoresCase(), with: "")
            .replacing(/<br\s*\/?>|<\/?(div|p|li|tr|ul|ol|h[1-6])(\s[^>]*)?>/.ignoresCase(), with: "\n")
            .replacing(/<\/?[a-zA-Z!][^>]*>/, with: "")
            .replacing(/\[sound:[^\]]*\]/, with: "")
        text = decodingEntities(text)

        return text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private static func decodingEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        let named = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "ndash": "–", "mdash": "—",
                     "hellip": "…", "rarr": "→", "larr": "←", "deg": "°", "times": "×", "middot": "·"]
        return text.replacing(/&(#x[0-9a-fA-F]{1,6}|#\d{1,7}|[a-zA-Z]+);/) { match -> String in
            let name = String(match.output.1)
            let code: UInt32? = if name.hasPrefix("#x") {
                UInt32(name.dropFirst(2), radix: 16)
            } else if name.hasPrefix("#") {
                UInt32(name.dropFirst())
            } else {
                nil
            }
            if let code, let scalar = Unicode.Scalar(code) { return String(Character(scalar)) }
            return named[name] ?? String(match.output.0)
        }
    }
}
