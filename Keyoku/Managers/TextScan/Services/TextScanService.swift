//
//  TextScanService.swift
//  Keyoku
//

import Foundation

protocol TextScanService: Sendable {
    /// Reads the text in one page image, in reading order. Returns an empty string when there is none.
    func recognizeText(in imageData: Data) async throws -> String
}
