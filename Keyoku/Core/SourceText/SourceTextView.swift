//
//  SourceTextView.swift
//  Keyoku
//

import SwiftUI
import SwiftfulUI

struct SourceTextDelegate {
    let deck: DeckModel

    var eventParameters: [String: Any]? {
        ["deck_id": deck.deckId, "source_text_length": deck.sourceText.count]
    }
}

struct SourceTextView: View {

    @State var presenter: SourceTextPresenter
    let delegate: SourceTextDelegate

    @State private var isShowingPDFPicker: Bool = false

    var body: some View {
        Form {
            Section {
                TextEditor(text: $presenter.draft)
                    .frame(minHeight: 220)
                    .accessibilityLabel("Source text")
                    .accessibilityIdentifier("DeckSourceTextEditor")
            } footer: {
                Label(
                    presenter.quizStatus,
                    systemImage: presenter.isLongEnoughForQuiz ? "checkmark.circle.fill" : "info.circle"
                )
                .accessibilityIdentifier("SourceTextQuizStatus")
            }

            Section("Add More") {
                Button("Add Text From PDF", systemImage: "doc.badge.plus") {
                    isShowingPDFPicker = true
                }
                .disabled(presenter.isReading)

                ScanNotesView(
                    isUnlocked: presenter.isScanUnlocked,
                    isReading: presenter.isReading,
                    characterCount: nil,
                    errorMessage: presenter.errorMessage,
                    onPagesSelected: { presenter.onScanPagesSelected($0) },
                    onScanFailed: { presenter.onReadFailed($0) },
                    onUnlockPressed: { presenter.onScanUnlockPressed() },
                    onClearPressed: nil
                )
                if !presenter.isScanUnlocked, let errorMessage = presenter.errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Source Text")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    presenter.onCancelPressed()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    presenter.onSavePressed()
                }
                .disabled(!presenter.canSave)
            }
        }
        .interactiveDismissDisabled(presenter.hasChanges)
        .fileImporter(isPresented: $isShowingPDFPicker, allowedContentTypes: [.pdf]) { result in
            presenter.onPDFSelected(result: result)
        }
        .onAppear {
            presenter.onViewAppear(delegate: delegate)
        }
        .onDisappear {
            presenter.onViewDisappear(delegate: delegate)
        }
    }
}

#Preview("Enough Text") {
    let builder = CoreBuilder(interactor: CoreInteractor(container: DevPreview.shared.container()))
    return RouterView { router in
        builder.sourceTextView(router: router, delegate: SourceTextDelegate(deck: .mock))
    }
}

#Preview("Short Text") {
    let builder = CoreBuilder(interactor: CoreInteractor(container: DevPreview.shared.container()))
    return RouterView { router in
        builder.sourceTextView(router: router, delegate: SourceTextDelegate(deck: DeckModel.mocks[1]))
    }
}

extension CoreBuilder {

    func sourceTextView(router: AnyRouter, delegate: SourceTextDelegate) -> some View {
        SourceTextView(
            presenter: SourceTextPresenter(
                interactor: interactor,
                router: CoreRouter(router: router, builder: self),
                deck: delegate.deck
            ),
            delegate: delegate
        )
    }

}

extension CoreRouter {

    func showSourceTextView(deck: DeckModel) {
        router.showScreen(.sheet) { router in
            builder.sourceTextView(router: router, delegate: SourceTextDelegate(deck: deck))
        }
    }

}
