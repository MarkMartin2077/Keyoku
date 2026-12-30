//
//  DelimitedText.swift
//  Keyoku
//

import Foundation

/// Reads and writes rows of text separated by commas, semicolons or tabs (RFC 4180 quoting).
enum DelimitedText {

    static let delimiters: [Unicode.Scalar] = ["\t", ";", ","]

    /// Splits text into rows. A quoted field can hold delimiters, line breaks and doubled quotes. Blank lines are dropped.
    static func rows(in text: String, delimiter: Unicode.Scalar, limit: Int = .max) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var isQuoted = false
        var isAtFieldStart = true

        func endField() {
            row.append(String(field))
            field.removeAll()
            isAtFieldStart = true
        }
        func endRow() {
            endField()
            if row.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                rows.append(row)
            }
            row = []
        }

        let scalars = text.unicodeScalars
        var index = scalars.startIndex
        while index < scalars.endIndex, rows.count < limit {
            let scalar = scalars[index]
            let next = scalars.index(after: index)
            index = next

            if isQuoted {
                if scalar != "\"" {
                    field.append(scalar)
                } else if next < scalars.endIndex, scalars[next] == "\"" {
                    field.append("\"")
                    index = scalars.index(after: next)
                } else {
                    isQuoted = false
                }
            } else if scalar == "\"", isAtFieldStart {
                isQuoted = true
                isAtFieldStart = false
            } else if scalar == delimiter {
                endField()
            } else if scalar == "\n" {
                endRow()
            } else if scalar == "\r" {
                if next == scalars.endIndex || scalars[next] != "\n" { endRow() }
            } else {
                field.append(scalar)
                isAtFieldStart = false
            }
        }
        if rows.count < limit, !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }

    /// Picks the delimiter that splits the first rows most evenly into two or more columns.
    static func detectDelimiter(in text: String) -> Unicode.Scalar {
        let scores = delimiters.map { delimiter -> (delimiter: Unicode.Scalar, score: Double) in
            let sample = rows(in: text, delimiter: delimiter, limit: 25)
            let columnCounts = Dictionary(grouping: sample.map(\.count).filter { $0 > 1 }, by: { $0 }).mapValues(\.count)
            return (delimiter, Double(columnCounts.values.max() ?? 0) / Double(max(sample.count, 1)))
        }
        let best = scores.map(\.score).max() ?? 0
        return scores.first { $0.score == best && best > 0 }?.delimiter ?? ","
    }

    static func text(from rows: [[String]], delimiter: Unicode.Scalar, lineBreak: String) -> String {
        rows.map { row in
            row.map { quoted($0, delimiter: delimiter) }.joined(separator: String(delimiter)) + lineBreak
        }
        .joined()
    }

    private static func quoted(_ field: String, delimiter: Unicode.Scalar) -> String {
        let needsQuotes = field.unicodeScalars.contains { $0 == delimiter || $0 == "\"" || $0 == "\n" || $0 == "\r" }
            || field.hasPrefix("#")
        return needsQuotes ? "\"" + field.replacing("\"", with: "\"\"") + "\"" : field
    }
}
