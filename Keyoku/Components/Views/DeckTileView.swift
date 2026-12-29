//
//  DeckTileView.swift
//  Keyoku
//

import SwiftUI

/// A colored deck tile for horizontal shelves. It grows with the text size instead of truncating.
struct DeckTileView: View {

    let name: String?
    let color: Color
    var imageUrl: String?
    var detail: String?
    var badge: String?
    var width: CGFloat = 165
    var minHeight: CGFloat = 110
    let accessibilityLabel: String
    var accessibilityHint: String = ""
    let onTap: (() -> Void)?

    @ScaledMetric private var textScale: CGFloat = 1

    private var scaledWidth: CGFloat {
        min(width * max(textScale, 1), 280)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let name {
                Text(name)
                    .font(.headline)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { captions }
                VStack(alignment: .leading, spacing: 4) { captions }
            }
        }
        .foregroundStyle(.white)
        .padding()
        .frame(width: scaledWidth, alignment: .topLeading)
        .frame(minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)
        .background { tileBackground }
        .clipShape(.rect(cornerRadius: 16))
        .anyButton(.press) {
            onTap?()
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }

    @ViewBuilder
    private var captions: some View {
        if let detail {
            Text(detail)
                .font(.caption)
        }
        if let badge {
            Text(badge)
                .font(.caption)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.black.opacity(0.2), in: .capsule)
        }
    }

    private var tileBackground: some View {
        color
            .overlay {
                if let imageUrl {
                    ImageLoaderView(urlString: imageUrl)
                        .aspectRatio(contentMode: .fill)
                    Color.black.opacity(0.35)
                } else {
                    // Keeps the small white captions readable on the lighter deck colors.
                    LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
                }
            }
    }
}

#Preview("Full Data") {
    DeckTileView(
        name: "World Capitals",
        color: .blue,
        detail: "12 cards",
        badge: "3 due",
        accessibilityLabel: "World Capitals, 12 cards, 3 due",
        onTap: { }
    )
    .fixedSize(horizontal: false, vertical: true)
}

#Preview("Large Text") {
    DeckTileView(
        name: "World Capitals",
        color: .purple,
        detail: "12 cards",
        badge: "3 due",
        accessibilityLabel: "World Capitals, 12 cards, 3 due",
        onTap: { }
    )
    .fixedSize(horizontal: false, vertical: true)
    .dynamicTypeSize(.accessibility5)
}

#Preview("Name Only") {
    DeckTileView(name: "Biology", color: .green, accessibilityLabel: "Biology", onTap: nil)
        .fixedSize(horizontal: false, vertical: true)
}
