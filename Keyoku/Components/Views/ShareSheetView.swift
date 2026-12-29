//
//  ShareSheetView.swift
//  Keyoku
//

import SwiftUI
import UIKit

/// The system share sheet for a file.
struct ShareSheetView: UIViewControllerRepresentable {

    let fileURL: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}

#Preview {
    ShareSheetView(fileURL: URL.temporaryDirectory.appending(path: "Biology.csv"))
}
