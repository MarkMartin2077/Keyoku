//
//  ImportDeckView.swift
//  Keyoku
//

import SwiftUI
import UniformTypeIdentifiers

struct ImportDeckDelegate {
    var source: String = "decks"

    var eventParameters: [String: Any]? {
        ["source": source]
    }
}

struct ImportDeckView: View {

    @State var presenter: ImportDeckPresenter
    let delegate: ImportDeckDelegate

    @State private var isShowingFilePicker: Bool = false

    /// Anki doesn't declare a type for its files, so they're matched by extension.
    private static let fileTypes: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText]
        + ["apkg", "colpkg"].compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        Form {
            fileSection

            if presenter.hasCards {
                Section("Deck Name") {
                    TextField("Deck name", text: $presenter.deckName)
                        .accessibilityIdentifier("ImportDeckNameField")
                }

                Section {
                    Toggle("Swap questions and answers", isOn: $presenter.isSwapped)

                    ForEach(presenter.previewCards.enumerated(), id: \.offset) { _, card in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(card.question)
                                .font(.body.weight(.medium))
                            Text(card.answer)
                                .foregroundStyle(.secondary)
                        }
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("^[\(presenter.cardCount) card](inflect: true)")
                        .accessibilityIdentifier("ImportCardCount")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if presenter.cardCount > presenter.previewCards.count {
                            Text("Showing the first \(presenter.previewCards.count).")
                        }
                        ForEach(presenter.notes, id: \.self) { note in
                            Text(note)
                        }
                    }
                }
            }
        }
        .navigationTitle("Import Cards")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    presenter.onCancelPressed()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Import") {
                    presenter.onImportPressed()
                }
                .disabled(!presenter.canImport)
            }
        }
        .fileImporter(isPresented: $isShowingFilePicker, allowedContentTypes: Self.fileTypes) { result in
            presenter.onFileSelected(result: result)
        }
        .onAppear {
            presenter.onViewAppear(delegate: delegate)
        }
        .onDisappear {
            presenter.onViewDisappear(delegate: delegate)
        }
    }

    private var fileSection: some View {
        Section {
            Button(presenter.hasCards ? "Choose Another File" : "Choose File", systemImage: "folder") {
                isShowingFilePicker = true
            }
            .disabled(presenter.isReading)
            .accessibilityIdentifier("ImportChooseFileButton")

            if presenter.isReading {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Reading cards…")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }

            if let errorMessage = presenter.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("ImportError")
            }
        } footer: {
            if !presenter.hasCards {
                Text("Works with CSV and tab-separated files that have a question column and an answer column, and with Anki decks (.apkg). Text is imported, but images, sounds and review history aren't.")
            }
        }
    }
}

#Preview {
    let builder = CoreBuilder(interactor: CoreInteractor(container: DevPreview.shared.container()))
    return RouterView { router in
        builder.importDeckView(router: router, delegate: ImportDeckDelegate())
    }
}

extension CoreBuilder {

    func importDeckView(router: AnyRouter, delegate: ImportDeckDelegate) -> some View {
        ImportDeckView(
            presenter: ImportDeckPresenter(
                interactor: interactor,
                router: CoreRouter(router: router, builder: self)
            ),
            delegate: delegate
        )
    }

}

extension CoreRouter {

    func showImportDeckView() {
        router.showScreen(.sheet) { router in
            builder.importDeckView(router: router, delegate: ImportDeckDelegate())
        }
    }

}
