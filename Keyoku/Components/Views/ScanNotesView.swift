//
//  ScanNotesView.swift
//  Keyoku
//

import SwiftUI
import SwiftfulUI
import PhotosUI

/// Turns paper notes into source text: camera or photos for Premium, an offer for everyone else.
/// Shown as rows inside a `Form` section.
struct ScanNotesView: View {

    let isUnlocked: Bool
    let isReading: Bool
    /// Characters read so far, or `nil` before anything has been scanned.
    let characterCount: Int?
    let errorMessage: String?
    let onPagesSelected: (([Data]) -> Void)?
    let onScanFailed: ((Error) -> Void)?
    let onUnlockPressed: (() -> Void)?
    let onClearPressed: (() -> Void)?

    @State private var isShowingCamera: Bool = false
    @State private var photoItems: [PhotosPickerItem] = []

    var body: some View {
        Group {
            if !isUnlocked {
                lockedContent
            } else if isReading {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Reading your notes…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                if let characterCount {
                    scannedRow(characterCount: characterCount)
                } else {
                    sourceButtons
                }
                if let errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                }
            }
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            DocumentCameraView(
                onScanned: { pages in
                    isShowingCamera = false
                    onPagesSelected?(pages)
                },
                onFailed: { error in
                    isShowingCamera = false
                    onScanFailed?(error)
                },
                onCancelled: { isShowingCamera = false }
            )
            .ignoresSafeArea()
        }
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            photoItems = []
            Task { await loadPhotos(items) }
        }
    }

    private var lockedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Scan paper notes with Premium", systemImage: "doc.viewfinder")
                .font(.headline)
            Text("Point your camera at a page, or pick photos of it, and Keyoku reads the text for you.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("See Premium")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.accentColor, in: .rect(cornerRadius: 12))
                .anyButton(.press) {
                    onUnlockPressed?()
                }
                .accessibilityIdentifier("ScanUnlockButton")
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var sourceButtons: some View {
        if DocumentCameraView.isSupported {
            Button("Scan with Camera", systemImage: "camera") {
                isShowingCamera = true
            }
        }
        PhotosPicker(selection: $photoItems, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .images) {
            Label("Choose Photos of Notes", systemImage: "photo.on.rectangle")
        }
        .accessibilityIdentifier("ScanPhotosPicker")
    }

    private func scannedRow(characterCount: Int) -> some View {
        HStack(spacing: 12) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notes scanned")
                    Text("\(characterCount) characters")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Remove", role: .destructive) {
                onClearPressed?()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove scanned notes")
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        do {
            var pages: [Data] = []
            for item in items {
                if let data = try await item.loadTransferable(type: Data.self) {
                    pages.append(data)
                }
            }
            onPagesSelected?(pages)
        } catch {
            onScanFailed?(error)
        }
    }
}

#Preview("Free") {
    Form {
        ScanNotesView(isUnlocked: false, isReading: false, characterCount: nil, errorMessage: nil, onPagesSelected: nil, onScanFailed: nil, onUnlockPressed: { }, onClearPressed: nil)
    }
}

#Preview("Ready") {
    Form {
        ScanNotesView(isUnlocked: true, isReading: false, characterCount: nil, errorMessage: nil, onPagesSelected: { _ in }, onScanFailed: nil, onUnlockPressed: nil, onClearPressed: nil)
    }
}

#Preview("Reading") {
    Form {
        ScanNotesView(isUnlocked: true, isReading: true, characterCount: nil, errorMessage: nil, onPagesSelected: nil, onScanFailed: nil, onUnlockPressed: nil, onClearPressed: nil)
    }
}

#Preview("Scanned") {
    Form {
        ScanNotesView(isUnlocked: true, isReading: false, characterCount: 1840, errorMessage: nil, onPagesSelected: nil, onScanFailed: nil, onUnlockPressed: nil, onClearPressed: { })
    }
}

#Preview("No Text Found") {
    Form {
        ScanNotesView(isUnlocked: true, isReading: false, characterCount: nil, errorMessage: "No readable text was found. Try a sharper, well-lit photo of the page.", onPagesSelected: { _ in }, onScanFailed: nil, onUnlockPressed: nil, onClearPressed: nil)
    }
}
