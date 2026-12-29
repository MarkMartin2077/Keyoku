//
//  LaunchEvent.swift
//  Keyoku
//

import SwiftUI

/// Something outside the app that asks it to open a screen: a widget or link, a Spotlight result,
/// a notification, or a Home Screen quick action.
///
/// The tab bar receives these and Home acts on them. Home may not be on screen, so the tab bar
/// switches to it and holds the event until Home picks it up.
struct LaunchEvent: Equatable {

    enum Source {
        case url(URL)
        case spotlight(NSUserActivity)
        case pushNotification(Notification)
        case quickAction(Notification)
    }

    let id = UUID()
    let source: Source
    var dateReceived = Date()

    /// Decks load after the app appears. Opening a deck or a session has to wait for them, creating a deck doesn't.
    var needsDecks: Bool {
        switch source {
        case .url(let url):
            return url.host() != "create"
        case .spotlight:
            return true
        case .pushNotification(let notification):
            let id = notification.userInfo?["notification_id"] as? String
            return id?.hasPrefix("create") != true
        case .quickAction:
            return false
        }
    }

    static func == (lhs: LaunchEvent, rhs: LaunchEvent) -> Bool {
        lhs.id == rhs.id
    }
}

extension EnvironmentValues {
    /// The event waiting for Home. Home sets it to nil when it takes it.
    @Entry var launchEvent: Binding<LaunchEvent?> = .constant(nil)
}
