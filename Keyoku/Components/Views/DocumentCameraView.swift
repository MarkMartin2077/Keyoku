//
//  DocumentCameraView.swift
//  Keyoku
//

import SwiftUI
import VisionKit

/// The system document scanner. Returns each scanned page as JPEG data.
struct DocumentCameraView: UIViewControllerRepresentable {

    let onScanned: ([Data]) -> Void
    let onFailed: (Error) -> Void
    let onCancelled: () -> Void

    static var isSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var parent: DocumentCameraView

        init(parent: DocumentCameraView) {
            self.parent = parent
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            // One page at a time: full-size scans are too big to hold several of uncompressed.
            let pages = (0..<scan.pageCount).compactMap { index in
                autoreleasepool { scan.imageOfPage(at: index).jpegData(compressionQuality: 0.85) }
            }
            parent.onScanned(pages)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.onFailed(error)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.onCancelled()
        }
    }
}
