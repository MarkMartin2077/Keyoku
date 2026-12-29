//
//  OnboardingPageView.swift
//  Keyoku
//
//

import SwiftUI

struct OnboardingPageView: View {

    let illustration: AnyView
    let title: String?
    let subtitle: String?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                content
                    .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            Spacer()

            illustration
                .frame(height: 260)
                .padding(.bottom, 40)

            VStack(spacing: 12) {
                if let title {
                    Text(title)
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                }

                if let subtitle {
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("Full Data") {
    OnboardingPageView(
        illustration: AnyView(
            Image(systemName: "sparkles")
                .font(.system(size: 80))
                .foregroundStyle(.accent)
        ),
        title: "Create with Intelligence",
        subtitle: "Generate flashcards instantly from any text using Apple Intelligence."
    )
}

#Preview("No Subtitle") {
    OnboardingPageView(
        illustration: AnyView(
            Image(systemName: "rectangle.stack.fill")
                .font(.system(size: 80))
                .foregroundStyle(.purple)
        ),
        title: "Organize Your Way",
        subtitle: nil
    )
}

#Preview("No Illustration") {
    OnboardingPageView(
        illustration: AnyView(EmptyView()),
        title: "Track Your Progress",
        subtitle: "Study daily and watch your knowledge grow."
    )
}
