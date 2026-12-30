//
//  TextScanManager.swift
//  Keyoku
//

import Foundation

enum TextScanError: LocalizedError, Equatable {
    case noText

    var errorDescription: String? {
        String(localized: "No readable text was found. Try a sharper, well-lit photo of the page.")
    }
}

/// Turns photos of paper notes into source text.
@MainActor
@Observable
final class TextScanManager {

    private let service: TextScanService
    private let logManager: LogManager?

    init(service: TextScanService, logManager: LogManager? = nil) {
        self.service = service
        self.logManager = logManager
    }

    /// Reads every page in order. Throws `TextScanError.noText` when none of them has text.
    func recognizeText(in pages: [Data]) async throws -> String {
        logManager?.trackEvent(event: Event.scanStart(pageCount: pages.count))
        do {
            var texts: [String] = []
            for page in pages {
                try Task.checkCancellation()
                let text = try await service.recognizeText(in: page).trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    texts.append(text)
                }
            }
            guard !texts.isEmpty else { throw TextScanError.noText }

            let fullText = texts.joined(separator: "\n\n")
            logManager?.trackEvent(event: Event.scanSuccess(pageCount: pages.count, textLength: fullText.count))
            return fullText
        } catch {
            logManager?.trackEvent(event: Event.scanFail(error: error))
            throw error
        }
    }

    enum Event: LoggableEvent {
        case scanStart(pageCount: Int)
        case scanSuccess(pageCount: Int, textLength: Int)
        case scanFail(error: Error)

        var eventName: String {
            switch self {
            case .scanStart:    return "TextScanMan_Scan_Start"
            case .scanSuccess:  return "TextScanMan_Scan_Success"
            case .scanFail:     return "TextScanMan_Scan_Fail"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .scanStart(pageCount: let count):
                return ["page_count": count]
            case .scanSuccess(pageCount: let count, textLength: let length):
                return ["page_count": count, "text_length": length]
            case .scanFail(error: let error):
                return error.eventParameters
            }
        }

        var type: LogType {
            switch self {
            case .scanFail: return .warning
            default:        return .analytic
            }
        }
    }
}
