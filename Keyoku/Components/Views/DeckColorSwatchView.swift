//
//  DeckColorSwatchView.swift
//  Keyoku
//

import SwiftUI

struct DeckColorSwatchView: View {

    let deckColor: DeckColor
    let isSelected: Bool
    let onTap: (() -> Void)?

    var body: some View {
        Circle()
            .fill(deckColor.color)
            .frame(width: 30, height: 30)
            .overlay {
                if isSelected {
                    Circle()
                        .strokeBorder(.white, lineWidth: 2.5)
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .scaleEffect(isSelected ? 1.15 : 1.0)
            .shadow(color: deckColor.color.opacity(isSelected ? 0.6 : 0.3), radius: isSelected ? 4 : 2, y: 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .anyButton(.press) {
                onTap?()
            }
            .accessibilityLabel(deckColor.displayName)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Row") {
    HStack(spacing: 0) {
        ForEach(DeckColor.pickerColors, id: \.self) { deckColor in
            DeckColorSwatchView(deckColor: deckColor, isSelected: deckColor == .blue, onTap: { })
        }
    }
    .padding()
}

#Preview("Unselected") {
    DeckColorSwatchView(deckColor: .green, isSelected: false, onTap: nil)
}
