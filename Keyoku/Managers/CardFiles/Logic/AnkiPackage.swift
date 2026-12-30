//
//  AnkiPackage.swift
//  Keyoku
//

import Foundation
import SQLite3

/// Reads the notes in an Anki `.apkg` file: a zip archive holding a SQLite database.
enum AnkiPackage {

    static func candidates(in data: Data) throws -> [ImportedCard?] {
        let archive = try ZipArchive(data: data)

        // Newer exports compress the real database in a way iOS can't unpack, and add an
        // older-format one that only holds a note telling people to update Anki.
        guard !archive.fileNames.contains("collection.anki21b") else { throw CardFileError.newerAnkiFormat }
        guard let databaseName = ["collection.anki21", "collection.anki2"].first(where: archive.fileNames.contains) else {
            throw CardFileError.unreadable
        }

        // SQLite opens files, not memory.
        let databaseURL = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).anki2")
        try archive.contents(of: databaseName).write(to: databaseURL)
        defer { try? FileManager.default.removeItem(at: databaseURL) }

        return try noteFields(at: databaseURL).flatMap { AnkiNote.cards(fields: $0) }
    }

    private static func noteFields(at url: URL) throws -> [[String]] {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        guard sqlite3_open_v2(url.path(percentEncoded: false), &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            throw CardFileError.unreadable
        }

        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, "SELECT flds FROM notes ORDER BY id", -1, &statement, nil) == SQLITE_OK else {
            throw CardFileError.unreadable
        }

        var notes: [[String]] = []
        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            if let text = sqlite3_column_text(statement, 0) {
                // Anki joins a note's fields with the unit separator character.
                notes.append(String(cString: text).components(separatedBy: "\u{1f}"))
            }
            result = sqlite3_step(statement)
        }
        guard result == SQLITE_DONE else { throw CardFileError.unreadable }
        return notes
    }
}
