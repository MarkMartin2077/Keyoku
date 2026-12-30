//
//  CardTextFile.swift
//  Keyoku
//

import Foundation

/// Turns CSV files and Anki's plain text exports into cards, and cards into those files.
enum CardTextFile {

    private static let questionHeaders: Set<String> = ["question", "front", "term", "prompt"]
    private static let answerHeaders: Set<String> = ["answer", "back", "definition", "response"]

    // MARK: - Reading

    static func candidates(in data: Data) throws -> [ImportedCard?] {
        guard let text = decodedText(data) else { throw CardFileError.unreadable }
        let (header, body) = splitAnkiHeader(text)

        let delimiter = header.delimiter ?? DelimitedText.detectDelimiter(in: body)
        var rows = DelimitedText.rows(in: body, delimiter: delimiter)

        var questionColumn: Int?
        var answerColumn: Int?
        if let names = rows.first?.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }),
           let question = names.firstIndex(where: questionHeaders.contains),
           let answer = names.firstIndex(where: answerHeaders.contains) {
            questionColumn = question
            answerColumn = answer
            rows.removeFirst()
        }

        return rows.map { row in
            if let questionColumn, let answerColumn {
                guard row.indices.contains(questionColumn), row.indices.contains(answerColumn) else { return nil }
                return AnkiNote.card(question: row[questionColumn], answer: row[answerColumn], isHTML: header.isHTML)
            }
            let fields = row.enumerated().filter { !header.metadataColumns.contains($0.offset) }.map(\.element)
            return AnkiNote.card(fields: fields, isHTML: header.isHTML)
        }
    }

    /// Spreadsheet apps often save in UTF-16 or Windows Latin rather than UTF-8.
    static func decodedText(_ data: Data) -> String? {
        let text: String?
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            text = String(data: data, encoding: .utf16)
        } else {
            text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252)
        }
        // A NUL never appears in real text, so this is some other kind of file.
        guard let text, !text.unicodeScalars.contains("\0") else { return nil }
        return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    }

    private struct AnkiHeader {
        var delimiter: Unicode.Scalar?
        var isHTML = false
        /// Columns holding an Anki tag, deck, note type or id rather than card text.
        var metadataColumns: Set<Int> = []
    }

    /// Anki's text exports start with lines like `#separator:tab`.
    private static func splitAnkiHeader(_ text: String) -> (header: AnkiHeader, body: String) {
        var header = AnkiHeader()
        var body = text[...]

        while body.hasPrefix("#") {
            let lineEnd = body.firstIndex(where: \.isNewline) ?? body.endIndex
            let parts = body[..<lineEnd].dropFirst().split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            // A first card that happens to start with "#" isn't a header.
            guard parts.count == 2, let key = parts.first?.lowercased() else { break }
            let value = String(parts[1])

            switch key {
            case "separator":
                header.delimiter = separator(named: value)
            case "html":
                header.isHTML = value.lowercased() == "true"
            case "tags column", "deck column", "notetype column", "guid column":
                if let column = Int(value) { header.metadataColumns.insert(column - 1) }
            case "tags", "deck", "notetype", "columns", "if matches":
                break
            default:
                return (header, String(body))
            }
            body = lineEnd == body.endIndex ? "" : body[body.index(after: lineEnd)...]
        }
        return (header, String(body))
    }

    private static func separator(named name: String) -> Unicode.Scalar? {
        switch name.lowercased() {
        case "tab":         return "\t"
        case "comma":       return ","
        case "semicolon":   return ";"
        case "pipe":        return "|"
        case "colon":       return ":"
        case "space":       return " "
        default:            return name.unicodeScalars.count == 1 ? name.unicodeScalars.first : nil
        }
    }

    // MARK: - Writing

    static func data(for cards: [FlashcardModel], format: CardExportFormat) -> Data {
        let rows = cards.map { [$0.question, $0.answer] }
        switch format {
        case .csv:
            // The byte order mark makes Excel read accents and other scripts correctly.
            let text = DelimitedText.text(from: [["question", "answer"]] + rows, delimiter: ",", lineBreak: "\r\n")
            return Data(("\u{FEFF}" + text).utf8)
        case .anki:
            let text = DelimitedText.text(from: rows, delimiter: "\t", lineBreak: "\n")
            return Data(("#separator:tab\n#html:false\n" + text).utf8)
        }
    }
}

enum CardExportFormat: String, CaseIterable, Sendable {
    case csv, anki

    var title: String {
        switch self {
        case .csv:  return String(localized: "Spreadsheet (CSV)")
        case .anki: return String(localized: "Anki Text File")
        }
    }

    var fileExtension: String {
        switch self {
        case .csv:  return "csv"
        case .anki: return "txt"
        }
    }
}
