//
//  SourceTextPresenter.swift
//  Keyoku
//

import SwiftUI

/// Views and edits the text a deck was made from. New text can be typed, pasted, or added
/// from a PDF or scanned notes. Quizzes are written from this text, so it also says when there's enough.
@Observable
@MainActor
class SourceTextPresenter {

    private let interactor: SourceTextInteractor
    private let router: SourceTextRouter
    private let deckId: String
    private let savedText: String

    var draft: String
    private(set) var isReading: Bool = false
    private(set) var errorMessage: String?

    init(interactor: SourceTextInteractor, router: SourceTextRouter, deck: DeckModel) {
        self.interactor = interactor
        self.router = router
        self.deckId = deck.deckId
        self.savedText = deck.sourceText
        self.draft = deck.sourceText
    }

    var isScanUnlocked: Bool {
        interactor.isPremium
    }

    var hasChanges: Bool {
        draft != savedText
    }

    var canSave: Bool {
        hasChanges && !isReading
    }

    private var characterCount: Int {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).count
    }

    var isLongEnoughForQuiz: Bool {
        characterCount >= interactor.minQuizSourceLength
    }

    var quizStatus: String {
        let count = characterCount.formatted()
        if isLongEnoughForQuiz {
            return String(localized: "\(count) characters. That's enough to make quizzes.")
        }
        let remaining = (interactor.minQuizSourceLength - characterCount).formatted()
        return String(localized: "\(count) characters. Add \(remaining) more to make quizzes.")
    }

    func onViewAppear(delegate: SourceTextDelegate) {
        interactor.trackScreenEvent(event: Event.onAppear(delegate: delegate))
    }

    func onViewDisappear(delegate: SourceTextDelegate) {
        interactor.trackEvent(event: Event.onDisappear(delegate: delegate))
    }

    // MARK: - Adding Text

    func onPDFSelected(result: Result<URL, Error>) {
        interactor.trackEvent(event: Event.onPDFSelected)
        switch result {
        case .success(let url):
            Task {
                await addText { try await self.interactor.extractPDFText(from: url).text }
            }
        case .failure(let error):
            onReadFailed(error)
        }
    }

    func onScanPagesSelected(_ pages: [Data]) {
        interactor.trackEvent(event: Event.onScanSelected(pageCount: pages.count))
        Task {
            await addText { try await self.interactor.recognizeText(in: pages) }
        }
    }

    func onReadFailed(_ error: Error) {
        interactor.trackEvent(event: Event.onReadFail(error: error))
        errorMessage = error.localizedDescription
    }

    func onScanUnlockPressed() {
        interactor.trackEvent(event: Event.onScanUnlockPressed)
        router.showPaywallView(delegate: PaywallDelegate(source: "source_text_scan"))
    }

    /// Adds the text after what's already there, and never replaces it.
    func addText(from read: () async throws -> String) async {
        errorMessage = nil
        isReading = true
        defer { isReading = false }
        do {
            let text = try await read()
            draft = DeckDetailPresenter.combinedSourceText(existing: draft, new: text)
            interactor.trackEvent(event: Event.onTextAdded(textLength: text.count))
        } catch {
            onReadFailed(error)
        }
    }

    // MARK: - Finishing

    func onSavePressed() {
        interactor.trackEvent(event: Event.onSavePressed(textLength: draft.count))
        guard canSave, let deck = interactor.getDeck(id: deckId) else { return }

        do {
            try interactor.updateDeck(deck.updating(sourceText: draft.trimmingCharacters(in: .whitespacesAndNewlines)))
            interactor.trackEvent(event: Event.onSaveSuccess)
            interactor.playHaptic(option: .success)
            router.dismissScreen()
        } catch {
            interactor.trackEvent(event: Event.onSaveFail(error: error))
            router.showSimpleAlert(
                title: String(localized: "Couldn't Save Source Text"),
                subtitle: String(localized: "Please try again.")
            )
        }
    }

    func onCancelPressed() {
        interactor.trackEvent(event: Event.onCancelPressed(hasChanges: hasChanges))
        guard hasChanges else {
            router.dismissScreen()
            return
        }
        router.showDiscardSourceTextAlert { [weak self] in
            self?.onDiscardConfirmed()
        }
    }

    func onDiscardConfirmed() {
        interactor.trackEvent(event: Event.onDiscardConfirmed)
        router.dismissScreen()
    }
}

extension SourceTextPresenter {

    enum Event: LoggableEvent {
        case onAppear(delegate: SourceTextDelegate)
        case onDisappear(delegate: SourceTextDelegate)
        case onPDFSelected
        case onScanSelected(pageCount: Int)
        case onScanUnlockPressed
        case onTextAdded(textLength: Int)
        case onReadFail(error: Error)
        case onSavePressed(textLength: Int)
        case onSaveSuccess
        case onSaveFail(error: Error)
        case onCancelPressed(hasChanges: Bool)
        case onDiscardConfirmed

        var eventName: String {
            switch self {
            case .onAppear:             return "SourceTextView_Appear"
            case .onDisappear:          return "SourceTextView_Disappear"
            case .onPDFSelected:        return "SourceTextView_PDF_Selected"
            case .onScanSelected:       return "SourceTextView_Scan_Selected"
            case .onScanUnlockPressed:  return "SourceTextView_ScanUnlock_Pressed"
            case .onTextAdded:          return "SourceTextView_Text_Added"
            case .onReadFail:           return "SourceTextView_Read_Fail"
            case .onSavePressed:        return "SourceTextView_Save_Pressed"
            case .onSaveSuccess:        return "SourceTextView_Save_Success"
            case .onSaveFail:           return "SourceTextView_Save_Fail"
            case .onCancelPressed:      return "SourceTextView_Cancel_Pressed"
            case .onDiscardConfirmed:   return "SourceTextView_Discard_Confirmed"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .onAppear(delegate: let delegate), .onDisappear(delegate: let delegate):
                return delegate.eventParameters
            case .onScanSelected(pageCount: let count):
                return ["page_count": count]
            case .onTextAdded(textLength: let length), .onSavePressed(textLength: let length):
                return ["text_length": length]
            case .onCancelPressed(hasChanges: let hasChanges):
                return ["has_changes": hasChanges]
            case .onReadFail(error: let error), .onSaveFail(error: let error):
                return error.eventParameters
            default:
                return nil
            }
        }

        var type: LogType {
            switch self {
            case .onReadFail:   return .warning
            case .onSaveFail:   return .severe
            default:            return .analytic
            }
        }
    }
}
