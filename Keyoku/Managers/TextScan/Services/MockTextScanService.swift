//
//  MockTextScanService.swift
//  Keyoku
//

import Foundation

struct MockTextScanService: TextScanService {

    static let sampleText = """
        Photosynthesis is how plants turn light into chemical energy. It happens in the chloroplasts, \
        where chlorophyll absorbs mostly red and blue light. The light-dependent reactions split water, \
        release oxygen and make ATP and NADPH. The Calvin cycle then uses that ATP and NADPH to build \
        glucose from carbon dioxide.
        """

    var text: String = Self.sampleText
    var error: Error?

    func recognizeText(in imageData: Data) async throws -> String {
        if let error { throw error }
        return text
    }
}
