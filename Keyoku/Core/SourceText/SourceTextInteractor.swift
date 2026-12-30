//
//  SourceTextInteractor.swift
//  Keyoku
//

import SwiftUI

@MainActor
protocol SourceTextInteractor: GlobalInteractor {
    var isPremium: Bool { get }
    var minQuizSourceLength: Int { get }
    func getDeck(id: String) -> DeckModel?
    func updateDeck(_ deck: DeckModel) throws
    func extractPDFText(from url: URL) async throws -> (text: String, pageCount: Int)
    func recognizeText(in pages: [Data]) async throws -> String
}

extension CoreInteractor: SourceTextInteractor { }
