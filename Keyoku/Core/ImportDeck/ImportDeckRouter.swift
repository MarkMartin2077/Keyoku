//
//  ImportDeckRouter.swift
//  Keyoku
//

import SwiftUI

@MainActor
protocol ImportDeckRouter: GlobalRouter {
    func showSimpleAlert(title: String, subtitle: String?)
    func dismissScreen()
}

extension CoreRouter: ImportDeckRouter { }
