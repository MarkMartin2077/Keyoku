//
//  CardFileManager.swift
//  Keyoku
//

import Foundation

/// Reads cards from CSV and Anki files, and writes a deck's cards to them.
@MainActor
@Observable
final class CardFileManager {

    /// Plenty for text. Anki packages can be bigger because of their media, which isn't read.
    nonisolated static let maximumTextFileBytes = 20_000_000

    private let logManager: LogManager?

    init(logManager: LogManager? = nil) {
        self.logManager = logManager
    }

    func readCards(from url: URL) async throws -> ImportedCards {
        let fileType = url.pathExtension.lowercased()
        logManager?.trackEvent(event: Event.readStart(fileType: fileType))
        do {
            let imported = try await Task.detached(priority: .userInitiated) {
                try Self.cards(inFileAt: url)
            }.value
            logManager?.trackEvent(event: Event.readSuccess(fileType: fileType, imported: imported))
            return imported
        } catch {
            logManager?.trackEvent(event: Event.readFail(error: error))
            throw error
        }
    }

    /// Writes the deck's cards to a temporary file named after the deck, ready to share.
    func exportFile(for deck: DeckModel, format: CardExportFormat) throws -> URL {
        logManager?.trackEvent(event: Event.exportStart(format: format, cardCount: deck.flashcards.count))
        do {
            let folder = URL.temporaryDirectory.appending(path: "CardExports", directoryHint: .isDirectory)
            // Each export replaces the last, so shared files don't pile up.
            try? FileManager.default.removeItem(at: folder)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            let url = folder.appending(path: "\(Self.fileName(for: deck.name)).\(format.fileExtension)", directoryHint: .notDirectory)
            try CardTextFile.data(for: deck.flashcards, format: format).write(to: url, options: .atomic)
            logManager?.trackEvent(event: Event.exportSuccess(format: format))
            return url
        } catch {
            logManager?.trackEvent(event: Event.exportFail(error: error))
            throw error
        }
    }

    // MARK: - Helpers

    nonisolated static func cards(inFileAt url: URL) throws -> ImportedCards {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { throw CardFileError.unreadable }
        let candidates: [ImportedCard?]
        if ["apkg", "colpkg"].contains(url.pathExtension.lowercased()) {
            candidates = try AnkiPackage.candidates(in: data)
        } else {
            guard data.count <= maximumTextFileBytes else { throw CardFileError.tooLarge }
            candidates = try CardTextFile.candidates(in: data)
        }

        let imported = ImportedCards(suggestedName: url.deletingPathExtension().lastPathComponent, candidates: candidates)
        guard !imported.cards.isEmpty else { throw CardFileError.noCards }
        return imported
    }

    nonisolated static func fileName(for deckName: String) -> String {
        let name = deckName
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters))
            .joined(separator: "-")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".").union(.whitespaces))
            .prefix(60)
        return name.isEmpty ? "Keyoku" : String(name)
    }

    enum Event: LoggableEvent {
        case readStart(fileType: String)
        case readSuccess(fileType: String, imported: ImportedCards)
        case readFail(error: Error)
        case exportStart(format: CardExportFormat, cardCount: Int)
        case exportSuccess(format: CardExportFormat)
        case exportFail(error: Error)

        var eventName: String {
            switch self {
            case .readStart:        return "CardFileMan_Read_Start"
            case .readSuccess:      return "CardFileMan_Read_Success"
            case .readFail:         return "CardFileMan_Read_Fail"
            case .exportStart:      return "CardFileMan_Export_Start"
            case .exportSuccess:    return "CardFileMan_Export_Success"
            case .exportFail:       return "CardFileMan_Export_Fail"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .readStart(fileType: let fileType):
                return ["file_type": fileType]
            case .readSuccess(fileType: let fileType, imported: let imported):
                return [
                    "file_type": fileType,
                    "card_count": imported.cards.count,
                    "skipped_count": imported.skippedCount,
                    "over_limit_count": imported.overLimitCount
                ]
            case .exportStart(format: let format, cardCount: let count):
                return ["format": format.rawValue, "card_count": count]
            case .exportSuccess(format: let format):
                return ["format": format.rawValue]
            case .readFail(error: let error), .exportFail(error: let error):
                return error.eventParameters
            }
        }

        var type: LogType {
            switch self {
            case .readFail:     return .warning
            case .exportFail:   return .severe
            default:            return .analytic
            }
        }
    }
}
