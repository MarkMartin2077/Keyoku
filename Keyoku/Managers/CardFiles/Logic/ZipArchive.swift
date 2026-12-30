//
//  ZipArchive.swift
//  Keyoku
//

import Foundation
import Compression

/// Reads single files out of a zip archive, which is what an Anki package is.
/// Every offset and size comes from the file, so each one is checked before it's used.
struct ZipArchive {

    /// Bigger than any real card collection, and small enough to unpack in memory.
    static let maximumEntryBytes = 200_000_000

    private struct Entry {
        let method: Int
        let compressedSize: Int
        let size: Int
        let headerOffset: Int
    }

    private let data: Data
    private let entries: [String: Entry]

    var fileNames: Set<String> {
        Set(entries.keys)
    }

    init(data: Data) throws {
        self.data = data

        // The end record is 22 bytes plus a comment of up to 65,535 bytes.
        let lowestEndRecord = max(0, data.count - 22 - 65_535)
        guard data.count >= 22,
              let endRecord = stride(from: data.count - 22, through: lowestEndRecord, by: -1)
                .first(where: { data.integer(at: $0, bytes: 4) == 0x0605_4b50 }),
              let entryCount = data.integer(at: endRecord + 10, bytes: 2),
              var offset = data.integer(at: endRecord + 16, bytes: 4) else {
            throw CardFileError.unreadable
        }

        var entries: [String: Entry] = [:]
        for _ in 0..<entryCount {
            guard data.integer(at: offset, bytes: 4) == 0x0201_4b50,
                  let method = data.integer(at: offset + 10, bytes: 2),
                  let compressedSize = data.integer(at: offset + 20, bytes: 4),
                  let size = data.integer(at: offset + 24, bytes: 4),
                  let nameLength = data.integer(at: offset + 28, bytes: 2),
                  let extraLength = data.integer(at: offset + 30, bytes: 2),
                  let commentLength = data.integer(at: offset + 32, bytes: 2),
                  let headerOffset = data.integer(at: offset + 42, bytes: 4),
                  let nameBytes = data.slice(at: offset + 46, count: nameLength) else {
                throw CardFileError.unreadable
            }
            // Old zips can use non-UTF-8 names. The files we look for never do, so skip those entries.
            if let name = String(bytes: nameBytes, encoding: .utf8) {
                entries[name] = Entry(
                    method: method,
                    compressedSize: compressedSize,
                    size: size,
                    headerOffset: headerOffset
                )
            }
            offset += 46 + nameLength + extraLength + commentLength
        }
        self.entries = entries
    }

    func contents(of fileName: String) throws -> Data {
        guard let entry = entries[fileName],
              data.integer(at: entry.headerOffset, bytes: 4) == 0x0403_4b50,
              let nameLength = data.integer(at: entry.headerOffset + 26, bytes: 2),
              let extraLength = data.integer(at: entry.headerOffset + 28, bytes: 2),
              let packed = data.slice(at: entry.headerOffset + 30 + nameLength + extraLength, count: entry.compressedSize) else {
            throw CardFileError.unreadable
        }
        guard entry.size <= Self.maximumEntryBytes else { throw CardFileError.tooLarge }

        switch entry.method {
        case 0:
            return packed
        case 8:
            return try inflated(packed, size: entry.size)
        default:
            throw CardFileError.unreadable
        }
    }

    private func inflated(_ packed: Data, size: Int) throws -> Data {
        guard size > 0, !packed.isEmpty else { throw CardFileError.unreadable }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { destination in
            packed.withUnsafeBytes { source -> Int in
                guard let destination = destination.bindMemory(to: UInt8.self).baseAddress,
                      let source = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destination, size, source, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw CardFileError.unreadable }
        return output
    }
}

private extension Data {

    /// A little-endian integer, or `nil` past the end of the data.
    func integer(at offset: Int, bytes: Int) -> Int? {
        slice(at: offset, count: bytes)?.reversed().reduce(0) { $0 << 8 | Int($1) }
    }

    func slice(at offset: Int, count length: Int) -> Data? {
        guard offset >= 0, length >= 0, offset <= count, length <= count - offset else { return nil }
        let start = startIndex + offset
        return self[start..<start + length]
    }
}
