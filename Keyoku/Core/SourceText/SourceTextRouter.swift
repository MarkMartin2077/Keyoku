//
//  SourceTextRouter.swift
//  Keyoku
//

import SwiftUI

@MainActor
protocol SourceTextRouter: GlobalRouter {
    func showPaywallView(delegate: PaywallDelegate)
    func showDiscardSourceTextAlert(onDiscardPressed: @escaping @MainActor @Sendable () -> Void)
    func showSimpleAlert(title: String, subtitle: String?)
    func dismissScreen()
}

extension CoreRouter: SourceTextRouter {

    func showDiscardSourceTextAlert(onDiscardPressed: @escaping @MainActor @Sendable () -> Void) {
        router.showAlert(
            .alert,
            title: String(localized: "Discard Changes?"),
            subtitle: String(localized: "Your changes to this deck's source text won't be saved."),
            buttons: {
                AnyView(
                    Group {
                        Button("Discard", role: .destructive) {
                            onDiscardPressed()
                        }
                        Button("Keep Editing", role: .cancel) { }
                    }
                )
            }
        )
    }

}
