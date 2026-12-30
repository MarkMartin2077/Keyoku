//
//  ProdTextScanService.swift
//  Keyoku
//

import Foundation
import Vision

/// Reads text on the device with Vision, so scanned notes never leave it at this step.
struct ProdTextScanService: TextScanService {

    @concurrent
    func recognizeText(in imageData: Data) async throws -> String {
        let observations = try await RecognizeDocumentsRequest().perform(on: imageData)
        return observations
            .map(\.document.text.transcript)
            .joined(separator: "\n\n")
    }
}
